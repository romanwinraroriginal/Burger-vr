// Трекинг рук по камере телефона (MediaPipe Hands) + гироскоп -> данные для Godot
window.hands = [];
window.ori = [];
window.dbg = { cam: 'ждёт касания', hands: 0, fps: 0, ori: false, err: '' };
let started = false;
let frames = 0;
const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);

// ---------- ориентация телефона -> кватернион ----------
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
  window.dbg.ori = true;
}
async function startGyro() {
  try {
    if (typeof DeviceOrientationEvent !== 'undefined' && DeviceOrientationEvent.requestPermission) {
      await DeviceOrientationEvent.requestPermission();
    }
  } catch (e) {}
  window.addEventListener('deviceorientation', onOri, true);
}

// ---------- камера + руки ----------
async function start() {
  if (started) return;
  started = true;
  startGyro();
  try { await document.documentElement.requestFullscreen(); await screen.orientation.lock('landscape'); } catch (e) {}
  try {
    if (typeof Hands === 'undefined') throw new Error('MediaPipe не загрузился (нет интернета?)');
    window.dbg.cam = 'запрос камеры';
    const v = document.createElement('video');
    v.setAttribute('playsinline', ''); v.muted = true;
    v.style.cssText = 'position:fixed;left:6px;bottom:6px;width:96px;height:72px;opacity:0.5;pointer-events:none;z-index:50;border-radius:6px';
    document.body.appendChild(v);
    let stream;
    try {
      stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: { ideal: 'environment' }, width: { ideal: 640 }, height: { ideal: 480 }, frameRate: { ideal: 30 } }, audio: false });
    } catch (e) {
      stream = await navigator.mediaDevices.getUserMedia({ video: true, audio: false });
    }
    v.srcObject = stream;
    await v.play();
    window.dbg.cam = 'загрузка модели';
    const h = new Hands({ locateFile: f => 'https://cdn.jsdelivr.net/npm/@mediapipe/hands@0.4.1675469240/' + f });
    let complexity = 1;
    h.setOptions({ maxNumHands: 2, modelComplexity: complexity, minDetectionConfidence: 0.5, minTrackingConfidence: 0.6 });
    h.onResults(r => {
      frames++;
      window.dbg.cam = 'ок';
      window.dbg.vid = v.videoWidth + 'x' + v.videoHeight;
      window.hands = (r.multiHandLandmarks || []).map(l => {
        const palm = dist(l[0], l[9]) || 0.01;
        const tips = [8, 12, 16, 20].reduce((s, i) => s + dist(l[i], l[0]), 0) / 4;
        return {
          x: (l[0].x + l[5].x + l[9].x + l[13].x + l[17].x) / 5,
          y: (l[0].y + l[5].y + l[9].y + l[13].y + l[17].y) / 5,
          s: dist(l[5], l[17]),
          f: (tips / palm) < 1.5 ? 1 : 0,
          lm: l.map(p => [+p.x.toFixed(4), +p.y.toFixed(4), +p.z.toFixed(4)])
        };
      });
      window.dbg.hands = window.hands.length;
    });
    await h.initialize();
    window.dbg.cam = 'ждёт кадр';
    let slow = 0;
    setInterval(() => {
      window.dbg.fps = frames;
      if (frames > 0 && frames < 12 && complexity === 1) {
        if (++slow >= 3) { complexity = 0; h.setOptions({ modelComplexity: 0 }); window.dbg.cplx = 0; }
      } else slow = 0;
      frames = 0;
    }, 1000);
    let lastT = -1;
    const loop = async () => {
      if (v.readyState >= 2 && v.currentTime !== lastT) {
        lastT = v.currentTime;
        try { await h.send({ image: v }); } catch (e) { window.dbg.err = String(e.message || e); }
      }
      requestAnimationFrame(loop);
    };
    loop();
  } catch (e) {
    window.dbg.err = String(e.message || e);
    window.dbg.cam = 'ошибка';
    console.log('camera/hands error', e);
  }
}
addEventListener('pointerdown', start, true);
addEventListener('touchstart', start, true);
