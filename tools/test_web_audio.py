"""Focused export regressions; run with python -m unittest discover -s tools -p test_web_audio.py."""
from pathlib import Path
import tempfile
import unittest

import numpy as np
import soundfile as sf

import web_audio
from web import engine_patch


def engine_source():
    """最小的假 index.js：engine_patch 要找的每个锚点各一处（12-30 起；原来只有音频两处，11-11 加编号补丁后这两条测试一直是坏的）"""
    e = engine_patch
    one = [e.ANCHOR, e.COPY, e.FS_COPY, e.FETCH_A, e.GROW_A, e.REG_A, e.CH_A, e.FSS_A, e.DPR_A, e.GLID_A, e.DEPTH_A, e.GLN_A,
           "async connectPositionWorklet(start){" + e.POS_A + "}getPositionWorklet(){}", e.POSR_A, e.LOOP_A, e.STDIN_A]
    one += [e._glfree(t)[0] for t in e.GL_FREE_TABLES]
    one += [a + "body" + z for a, z in e.TEXT_IN[:1]] + [e.TEXT_IN[1][0] + "body" + e.TEXT_IN[1][1] + "body" + e.TEXT_IN[2][1]]
    return ";".join(one)


class WebAudioTests(unittest.TestCase):
    def test_export_preserves_stereo_duration_and_layer_alignment(self):
        with tempfile.TemporaryDirectory() as tmp:
            music = Path(tmp) / 'audio/music'
            music.mkdir(parents=True)
            rate, frames = 32000, 96007
            t = np.arange(frames) / rate
            x = np.column_stack((0.3 * np.sin(t * 440 * 2 * np.pi),
                                 0.2 * np.sin(t * 700 * 2 * np.pi))).astype('float32')
            for layer in ('base', 'pulse', 'drive'):
                (music / f'suno_battle1_{layer}.ogg').write_bytes(web_audio.encode(x, rate, 0.1))
            before = sum(p.stat().st_size for p in music.iterdir())
            stat = web_audio.shrink(tmp, 'B')
            infos = [sf.info(p) for p in music.iterdir()]
            self.assertEqual({i.samplerate for i in infos}, {24000})
            self.assertEqual({i.channels for i in infos}, {2})
            self.assertEqual(len({i.frames for i in infos}), 1)
            self.assertTrue(all(abs(i.duration - frames / rate) <= 1 / 24000 for i in infos))
            self.assertLess(stat['music'][1], before)

    def test_engine_patch_is_idempotent_and_shares_samples(self):
        source = engine_source()
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / 'index.js'
            p.write_text(source)
            engine_patch.patch_index_js(str(p))
            once = p.read_text()
            self.assertIn('getAudioBuffer(){return this._audioBuffer}', once)
            # 位置汇报处理器不接了、短循环交给浏览器（docs/50 §54.34）
            self.assertNotIn(engine_patch.POS_A, once)
            self.assertIn(engine_patch.POSR_B, once)
            self.assertIn(engine_patch.LOOP_B, once)
            engine_patch.patch_index_js(str(p))
            self.assertEqual(p.read_text(), once)

    def test_unknown_engine_fails_without_partial_write(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / 'index.js'
            p.write_text(engine_patch.ANCHOR)
            with self.assertRaises(SystemExit):
                engine_patch.patch_index_js(str(p))
            self.assertEqual(p.read_text(), engine_patch.ANCHOR)

    def test_existing_export_upgrades_without_duplicate_hooks(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / 'index.js'
            p.write_text(engine_source().replace(engine_patch.ANCHOR, engine_patch.ANCHOR + engine_patch.LEGACY_INJECT, 1))
            engine_patch.patch_index_js(str(p))
            self.assertEqual(p.read_text().count('window.__syAudioFree=function'), 1)
            self.assertIn(engine_patch.SHARE, p.read_text())
            self.assertNotIn(engine_patch.LEGACY_INJECT, p.read_text())

    def test_all_release_presets_include_layer_metadata(self):
        from encrypted_release import encrypted_preset
        source = (Path(__file__).resolve().parents[1] / 'game/export_presets.cfg').read_text(encoding='utf-8')
        for text in (source, encrypted_preset(source, 'test-template.exe')):
            filters = [line for line in text.splitlines() if line.startswith('include_filter=')]
            self.assertTrue(filters)
            self.assertTrue(all('audio/music/*.json' in line for line in filters))
            self.assertTrue(all('art/index.json' in line for line in filters))   # 运行时贴图索引（docs/189 §6.1）
            self.assertTrue(all('themes/*/theme.json' in line for line in filters))   # 主题清单（docs/359 §2）：ThemeDB 运行时读


if __name__ == '__main__':
    unittest.main()
