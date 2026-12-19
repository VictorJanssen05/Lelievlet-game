// @ts-check
// 4-DOF physics, fase 5: solver. Sums all forces and moments (hull, strips, centreboard, rudder, sails,
// stability), integrates (X, Y, psi, phi, u, v, p, r) with classic RK4 at a fixed DT = 1/120 s, and the sail
// hinges (deltaMain, omegaMain, deltaJib, omegaJib) with semi-implicit Euler. Live diagnostics for the
// instructor overlay. Pure: no THREE, CANNON or DOM.

/**
 * @typedef {Object} Phys4Controls
 * @property {number} tillerAngle   rad, + = tiller to SB
 * @property {number} mainSheetMax  rad, how far the boom may go out
 * @property {number} jibSheetMax   rad, how far the jib may go out ('auto' only)
 * @property {JibMode} jibMode
 * @property {number} boardDepth    0 = up .. 1 = down
 * @property {number=} hullRoughness 0..1 (default 0.25)
 * @property {CrewMember[]=} crew   default P4C.DEFAULT_CREW
 */

/**
 * @typedef {Object} Phys4Env
 * @property {number} windX  true wind at 10 m, world (SNAME), velocity it blows towards: north component (m/s)
 * @property {number} windY  east component (m/s)
 * @property {{x: number, y: number, N: number}=} ext  extra force from the world (bumping, mooring line, shore), frame 0 (N, Nm)
 * @property {{X: number, Y: number, psi: number}[]=} fleet  other sailing boats (SNAME world) that disturb the wind (fase 9)
 */

const P4Solver = (() => {
  const { clamp, normalizeAngle, worldToLevel, radToDeg } = P4M;
  const { massProperties, DEFAULT_CREW, I_BOOM, I_JIB_PIVOT } = P4C;
  const DT = 1 / 120, MAX_FRAME = 0.05;
  const RUDDER_STALL = (18 * Math.PI) / 180; // rudder CL peaks at 18 deg (BLADE_TABLE)

  /** @param {Partial<{X: number, Y: number, psi: number, phi: number, u: number, v: number, p: number, r: number}>=} init */
  function createBoat(init = {}) {
    return {
      X: 0, Y: 0, psi: 0, phi: 0, u: 0, v: 0, p: 0, r: 0, ...init,
      sail: P4Sails.createSailState(),
      acc: 0, time: 0,
      /** @type {any} */ diag: null,
    };
  }

  /**
   * Forces and moments for one state (used by every RK4 stage).
   * @param {number[]} s  [X, Y, psi, phi, u, v, p, r]
   * @param {SailState} sail
   * @param {Phys4Controls} input
   * @param {Phys4Env} env
   * @param {CrewMember[]} crew
   */
  function forces(s, sail, input, env, crew) {
    const st = { u: s[4], v: s[5], p: s[6], r: s[7], phi: s[3] };
    // fase 9: other boats disturb the wind the sails feel (lee bow lift, dirty air, bow wave of air)
    const wf = env.fleet && env.fleet.length ? P4Fleet.applyFleetWind(env.windX, env.windY, { X: s[0], Y: s[1], psi: s[2] }, env.fleet) : null;
    const w2 = worldToLevel(wf ? wf.x : env.windX, wf ? wf.y : env.windY, s[2]);
    const windRef_0 = { x: w2.x, y: w2.y, z: 0 };
    const hull = P4Hull.computeHullForces(st, { boardDepth: input.boardDepth, tillerAngle: input.tillerAngle, hullRoughness: input.hullRoughness ?? 0.25 });
    const sails = P4Sails.computeSails(st, sail, input, windRef_0);
    const roll = P4Stab.rollMoments(st.phi, st.p, crew);
    const elements = [...hull.strips, hull.centerboard, hull.rudder, sails.mainLow, sails.mainHigh, sails.jib];
    const ext = env.ext;
    let sumFx = hull.lon.Fx_hull + (ext ? ext.x : 0), sumFy = ext ? ext.y : 0, sumK = roll.K, sumN = ext ? ext.N : 0;
    for (const e of elements) { sumFx += e.F_0.x; sumFy += e.F_0.y; sumK += e.K; sumN += e.N; }
    return { st, hull, sails, roll, sumFx, sumFy, sumK, sumN, fleet: wf };
  }

  /** @param {number[]} s @param {ReturnType<typeof forces>} f @param {ReturnType<typeof massProperties>} mp */
  function derivs(s, f, mp) {
    const [, , psi, , u, v, p, r] = s;
    const M_u = mp.m_total + mp.m11, M_v = mp.m_total + mp.m22;
    const J_x = mp.I_xx + mp.I_44, J_z = mp.I_zz + mp.I_66;
    return [
      u * Math.cos(psi) - v * Math.sin(psi),   // dX/dt
      u * Math.sin(psi) + v * Math.cos(psi),   // dY/dt
      r,                                       // dpsi/dt
      p,                                       // dphi/dt
      (f.sumFx + M_v * v * r) / M_u,           // du/dt (Coriolis / Munk)
      (f.sumFy - M_u * u * r) / M_v,           // dv/dt
      f.sumK / J_x,                            // dp/dt
      (f.sumN - (mp.m22 - mp.m11) * u * v) / J_z, // dr/dt (+ Munk moment: added mass turns a sliding hull broadside)
    ];
  }

  /** @param {any} b */
  const toVec = (b) => [b.X, b.Y, b.psi, b.phi, b.u, b.v, b.p, b.r];

  /** one hinge, semi-implicit Euler, limited by its sheet. Returns the angular velocity at impact (0 = no impact). */
  function hinge(/** @type {SailState} */ ss, /** @type {'Main'|'Jib'} */ which, /** @type {number} */ tau, /** @type {number} */ I, /** @type {number} */ max, /** @type {number} */ dt) {
    const dKey = which === 'Main' ? 'deltaMain' : 'deltaJib', wKey = which === 'Main' ? 'omegaMain' : 'omegaJib';
    ss[wKey] += (tau / I) * dt;
    ss[dKey] += ss[wKey] * dt;
    let impact = 0;
    if (Math.abs(ss[dKey]) > max) {
      const sign = Math.sign(ss[dKey]);
      ss[dKey] = sign * max;
      if (ss[wKey] * sign > 0) { impact = ss[wKey]; ss[wKey] = 0; }
    }
    return impact;
  }

  /**
   * One fixed step of DT.
   * @param {ReturnType<typeof createBoat>} b
   * @param {Phys4Controls} input
   * @param {Phys4Env} env
   */
  function stepFixed(b, input, env, dt = DT) {
    const crew = input.crew ?? DEFAULT_CREW, mp = massProperties(crew);
    const s0 = toVec(b);
    // RK4 for the rigid body (sail angles held during the step)
    const f1 = forces(s0, b.sail, input, env, crew), k1 = derivs(s0, f1, mp);
    const s1 = s0.map((x, i) => x + 0.5 * dt * k1[i]), k2 = derivs(s1, forces(s1, b.sail, input, env, crew), mp);
    const s2 = s0.map((x, i) => x + 0.5 * dt * k2[i]), k3 = derivs(s2, forces(s2, b.sail, input, env, crew), mp);
    const s3 = s0.map((x, i) => x + dt * k3[i]), k4 = derivs(s3, forces(s3, b.sail, input, env, crew), mp);
    const s = s0.map((x, i) => x + (dt / 6) * (k1[i] + 2 * k2[i] + 2 * k3[i] + k4[i]));
    [b.X, b.Y, b.psi, b.phi, b.u, b.v, b.p, b.r] = s;
    b.psi = normalizeAngle(b.psi);

    // sail hinges, semi-implicit Euler with the torques from the start of the step
    const J_x = mp.I_xx + mp.I_44, J_z = mp.I_zz + mp.I_66;
    const mainMax = clamp(input.mainSheetMax, 0, P4Sails.MAIN_MAX);
    const impact = hinge(b.sail, 'Main', f1.sails.tauMain, I_BOOM, mainMax, dt);
    let gybeEvent = false;
    if (impact) {
      const g = P4Sails.gybeImpact(impact, Math.sign(impact), J_x, J_z);
      b.p += g.dp; b.r += g.dr; gybeEvent = g.gybeEvent;
    }
    const mode = input.jibMode || 'auto';
    if (mode === 'auto') hinge(b.sail, 'Jib', f1.sails.tauJib, I_JIB_PIVOT, clamp(input.jibSheetMax, 0, P4Sails.MAIN_MAX), dt);
    else { b.sail.deltaJib = f1.sails.deltaJib; b.sail.omegaJib = 0; }
    b.time += dt;
    b.diag = diagnostics(b, f1, crew, gybeEvent);
    return b.diag;
  }

  /** @param {any} b @param {ReturnType<typeof forces>} f @param {CrewMember[]} crew @param {boolean} gybeEvent */
  function diagnostics(b, f, crew, gybeEvent) {
    const S = f.sails, H = f.hull;
    /** weighted mean of r_0.x by |F_0.y| @param {FoilResult[]} list @param {number} fallback */
    const centre = (list, fallback) => {
      let w = 0, m = 0;
      for (const e of list) { const a = Math.abs(e.F_0.y); w += a; m += a * e.r_0.x; }
      return w > 1e-6 ? m / w : fallback;
    };
    const x_CE = centre([S.mainLow, S.mainHigh, S.jib], P4C.MAIN.xTack);
    const x_CLR = centre([H.centerboard, H.rudder, ...H.strips], P4C.CENTERBOARD.x);
    const speedOverWater = Math.hypot(b.u, b.v);
    const crewMass = crew.reduce((m, c) => m + c.mass, 0);
    const wa = S.mainLow1.wRaw_b;
    return {
      time: b.time, u: b.u, v: b.v, speedOverWater, heelDeg: radToDeg(b.phi),
      leewayAngle: speedOverWater > 0.05 ? Math.atan2(b.v, b.u) : 0,
      x_CE, x_CLR, lead: x_CE - x_CLR,
      x_pivot: Math.abs(b.r) > 0.02 ? clamp(-b.v / b.r, -4, 4) : null,
      apparentSpeed: Math.hypot(wa.x, wa.y), apparentAngle: S.gammaAW,
      alphaMain: S.mainLow.alpha, alphaMainHigh: S.mainHigh.alpha, alphaJib: S.jib.alpha, alphaRudder: H.rudder.alpha, alphaBoard: H.centerboard.alpha,
      rudderStalled: Math.abs(H.rudder.alpha) > RUDDER_STALL && Math.abs(H.rudder.alpha) < Math.PI - RUDDER_STALL,
      headerDeg: S.headerDeg, upwashDeg: S.upwashDeg, dumpingFactor: S.dumpingFactor, blanketFactor: S.blanketFactor,
      telltales: S.telltales, isByTheLee: S.isByTheLee, gybeEvent,
      isFlooding: P4Stab.flooding(b.phi, crewMass).isFlooding,
      deltaMain: b.sail.deltaMain, deltaJib: b.sail.deltaJib,
      mainF: Math.hypot(S.mainLow.F_0.x + S.mainHigh.F_0.x, S.mainLow.F_0.y + S.mainHigh.F_0.y), jibF: Math.hypot(S.jib.F_0.x, S.jib.F_0.y),
      sumFx: f.sumFx, sumFy: f.sumFy, sumK: f.sumK, sumN: f.sumN,
      fleetScale: f.fleet ? f.fleet.speedScale : 1, fleetShiftDeg: f.fleet ? radToDeg(f.fleet.angleShiftRad) : 0, fleetZone: f.fleet ? f.fleet.zone : '',
    };
  }

  /**
   * Advance by a frame time with a fixed-step accumulator (frame delta clamped to 0.05 s).
   * @param {ReturnType<typeof createBoat>} b @param {Phys4Controls} input @param {Phys4Env} env @param {number} frameDt
   */
  function advance(b, input, env, frameDt) {
    b.acc += clamp(frameDt, 0, MAX_FRAME);
    let gybe = false;
    while (b.acc >= DT) { b.acc -= DT; gybe = stepFixed(b, input, env).gybeEvent || gybe; }
    if (b.diag) b.diag.gybeEvent = gybe;
    return b.diag;
  }

  return { DT, MAX_FRAME, createBoat, forces, derivs, stepFixed, advance };
})();

if (typeof module !== 'undefined') module.exports = { P4Solver };
