extends RefCounted
## 网页里给玩家选中复制的文字块（反馈码、性能报告、日志；剪贴板接口不可用时的退路）。
## 不用 input / textarea：本作没有任何让玩家打字的地方，而 Toy 审核（12-23 起）见到输入框就要求接「玩家输入内容检测」（docs/99）。
## BOX 是一段 JS 函数：(文字, 样式) → 元素；元素自带 select() 全选，有焦点时 Ctrl+A 只选这一块、Ctrl+C 照常复制。
const BOX := """(function(t,css){var d=document.createElement('div');d.textContent=t;d.tabIndex=0;
d.style.cssText=css+';overflow:auto;white-space:pre-wrap;word-break:break-all;outline:none;-webkit-user-select:text;user-select:text';
d.select=function(){var r=document.createRange(),s=window.getSelection();r.selectNodeContents(d);s.removeAllRanges();s.addRange(r)};
d.addEventListener('keydown',function(e){e.stopPropagation();if((e.ctrlKey||e.metaKey)&&(e.key==='a'||e.key==='A')){e.preventDefault();d.select()}});return d})"""
