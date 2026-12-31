// 让浏览器画布像素比与来宾 XFCE 的两倍缩放匹配。
(() => {
  Object.defineProperty(window, 'devicePixelRatio', { get: () => 2, configurable: true });
  if (!/Mac/.test(navigator.platform)) return;
  // 只归一化 Mac 触控板的像素滚动；保留缩放、鼠标行滚动及本地菜单。
  const pending = [0, 0];
  let last = -Infinity;
  window.addEventListener('wheel', event => {
    if (!event.isTrusted || event.ctrlKey || event.deltaMode !== 0 || !event.cancelable) return;
    if (!(event.target instanceof Element) || !event.target.closest('canvas, video, #overlayInput, .video-container')) return;
    if (event.timeStamp - last > 400) pending.fill(0);
    last = event.timeStamp;
    event.stopImmediatePropagation();
    event.preventDefault();
    const delta = [event.deltaX, event.deltaY].map((amount, axis) => {
      if (amount * pending[axis] < 0) pending[axis] = 0;
      pending[axis] += amount * 0.9;
      const whole = Math.trunc(pending[axis]);
      pending[axis] -= whole;
      return whole;
    });
    for (let n = 0; n < 60 && delta.some(Boolean); n++) {
      const chunk = delta.map((value, axis) => {
        const part = Math.min(56, Math.max(-56, value));
        delta[axis] -= part;
        return part;
      });
      event.target.dispatchEvent(new WheelEvent('wheel', {
        bubbles: true, cancelable: true, composed: true, view: window,
        clientX: event.clientX, clientY: event.clientY, deltaX: chunk[0], deltaY: chunk[1],
        shiftKey: event.shiftKey, altKey: event.altKey, metaKey: event.metaKey
      }));
    }
  }, { capture: true, passive: false });
})();
