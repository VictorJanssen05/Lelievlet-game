// ===================== WIND STREAKS =====================
const STREAKS = isMobile ? 120 : 260;
const streakGeo = new THREE.BufferGeometry(); streakGeo.setAttribute('position', new THREE.BufferAttribute(new Float32Array(STREAKS * 6), 3));
const streakData = Array.from({ length: STREAKS }, () => ({ x: (rnd() - 0.5) * 80, y: 0.5 + rnd() * 7, z: (rnd() - 0.5) * 80, l: 0.6 + rnd() * 1.6 }));
const streaks = new THREE.LineSegments(streakGeo, new THREE.LineBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.16, depthWrite: false }));
streaks.frustumCulled = false; scene.add(streaks);
