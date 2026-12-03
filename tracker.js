// Трекинг рук по камере телефона (MediaPipe Hands) -> window.hands для Godot
window.hands = [];
window.ori = [];
// --- ориентация телефона (гироскоп) -> кватернион для Godot ---
const qmul = (a, b) => [
  a[0]*b[3] + a[3]*b[0] + a[1]*b[2] - a[2]*b[1],
  a[1]*b[3] + a[3]*b[1] + a[2]*b[0] - a[0]*b[2],
  a[2]*b[3] + a[3]*b[2] + a[0]*b[1] - a[1]*b[0],
  a[3]*b[3] - a[0]*b[0] - a[1]*b[1] - a[2]*b[2]];
function onOri(e) {
  if (e.alpha == null) return;
  const d = Math.PI / 180, x = e.beta * d, y = e.alpha * d, z = -e.gamma * d;
  const c1 = Math.cos(x/2), c2 = Math.cos(y/2), c3 = Math.cos(z/2);
  const s1 = Math.sin(x/2), s2 = Math.sin(y/2), s3 = Math.sin(z/2);
  let q = [s1*c2*c3 + c1*s2*s3, c1*s2*c3 - s1*c2*s3, c1*c2*s3 - s1*s2*c3, c1*c2*c3 + s1*s2*s3];
  q = qmul(q, [-Math.SQRT1_2, 0, 0, Math.SQRT1_2]);
  const ang = screen.orientation ? screen.orientation.angle : (window.orientation || 0);
  const o = -ang * d;
  window.ori = qmul(q, [0, 0, Math.sin(o/2), Math.cos(o/2)]);
}
async function startGyro() {
  try {
    if (typeof DeviceOrientationEvent !== 'undefined' && DeviceOrientationEvent.requestPermission) {
      await DeviceOrientationEvent.requestPermission();
    }
  } catch (e) {}
  window.addEventListener('deviceorientation', onOri, true);
}
let started = false;
const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);

async function start() {
  if (started) return;
  started = true;
  startGyro();
  try { await document.documentElement.requestFullscreen(); await screen.orientation.lock('landscape'); } catch (e) {}
  try {
    const v = document.createElement('video');
    v.setAttribute('playsinline', ''); v.muted = true;
    v.style.cssText = 'position:fixed;left:0;top:0;width:2px;height:2px;opacity:0.01;pointer-events:none';
    document.body.appendChild(v);
    v.srcObject = await navigator.mediaDevices.getUserMedia({
      video: { facingMode: 'environment', width: 640, height: 480 }, audio: false });
    await v.play();
    const h = new Hands({ locateFile: f => 'https://cdn.jsdelivr.net/npm/@mediapipe/hands@0.4.1675469240/' + f });
    h.setOptions({ maxNumHands: 2, modelComplexity: 0, minDetectionConfidence: 0.6, minTrackingConfidence: 0.5 });
    h.onResults(r => {
      window.hands = (r.multiHandLandmarks || []).map(l => {
        const palm = dist(l[0], l[9]) || 0.01;
        const tips = [8, 12, 16, 20].reduce((s, i) => s + dist(l[i], l[0]), 0) / 4;
        return { x: l[9].x, y: l[9].y, s: dist(l[5], l[17]), f: (tips / palm) < 1.5 ? 1 : 0 };
      });
    });
    const loop = async () => {
      if (v.readyState >= 2) { try { await h.send({ image: v }); } catch (e) {} }
      requestAnimationFrame(loop);
    };
    loop();
  } catch (e) { console.log('camera error', e); }
}
addEventListener('pointerdown', start, true);
addEventListener('touchstart', start, true);
