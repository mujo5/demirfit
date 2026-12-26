import React, { useEffect, useState } from 'react';
import { Pause, Play } from 'lucide-react';

interface ExerciseAnimationSVGProps {
  animationType: string;
  compact?: boolean;
}

export const ExerciseAnimationSVG: React.FC<ExerciseAnimationSVGProps> = ({
  animationType,
  compact = false,
}) => {
  const [playing, setPlaying] = useState(true);
  const [slowMo, setSlowMo] = useState(false);
  const [phase, setPhase] = useState(0); // 0..1 smooth sinusoidal rep phase

  useEffect(() => {
    if (!playing) return;
    let raf = 0;
    const start = performance.now();
    const periodMs = slowMo ? 4400 : 2300;
    const tick = (now: number) => {
      const elapsed = (now - start) % periodMs;
      const t = (Math.sin((elapsed / periodMs) * Math.PI * 2 - Math.PI / 2) + 1) / 2;
      setPhase(t);
      raf = requestAnimationFrame(tick);
    };
    raf = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(raf);
  }, [playing, slowMo]);

  const p = phase; // 0 = bottom/start, 1 = top/peak contraction

  const renderScene = () => {
    switch (animationType) {
      case 'bench_press':
      case 'incline_press':
      case 'chest_press_machine': {
        const isIncline = animationType === 'incline_press';
        const isMachine = animationType === 'chest_press_machine';
        if (isMachine) {
          const push = p * 34;
          return (
            <g>
              {/* Machine frame */}
              <rect x="64" y="45" width="12" height="125" rx="4" fill="#232838" />
              <rect x="52" y="164" width="120" height="8" rx="4" fill="#1e2433" />
              <rect x="76" y="76" width="12" height="58" rx="4" fill="#334155" />
              {/* Weight stack */}
              <rect x="34" y={92 - p * 18} width="22" height="44" rx="3" fill="#475569" stroke="#34d399" strokeWidth="1" />
              <line x1="45" y1="55" x2="45" y2={92 - p * 18} stroke="#64748b" strokeWidth="2" />
              {/* Person seated */}
              <circle cx="96" cy="68" r="10" fill="#cbd5e1" />
              <line x1="94" y1="78" x2="94" y2="128" stroke="#94a3b8" strokeWidth="10" strokeLinecap="round" />
              <line x1="94" y1="128" x2="126" y2="132" stroke="#64748b" strokeWidth="8" strokeLinecap="round" />
              <line x1="126" y1="132" x2="128" y2="164" stroke="#64748b" strokeWidth="7" strokeLinecap="round" />
              {/* Chest highlight */}
              <circle cx="101" cy="94" r={6 + p * 2} fill="#34d399" opacity={0.45 + p * 0.4} />
              {/* Moving handle arm */}
              <line x1={100 + push} y1="92" x2="108" y2="48" stroke="#475569" strokeWidth="5" strokeLinecap="round" />
              <line x1="96" y1="90" x2={108 + push} y2="92" stroke="#e2e8f0" strokeWidth="7" strokeLinecap="round" />
              <circle cx={112 + push} cy="92" r="5" fill="#34d399" />
              {/* Force arrow */}
              <path d="M138 72 L158 72 M152 67 L158 72 L152 77" stroke="#34d399" strokeWidth="2" fill="none" opacity="0.85" />
            </g>
          );
        }
        const barY = 104 - p * 40;
        const inclineRot = isIncline ? -26 : 0;
        return (
          <g>
            {/* Floor */}
            <line x1="20" y1="168" x2="200" y2="168" stroke="#2d3448" strokeWidth="3" />
            {/* Bench */}
            <g transform={`rotate(${inclineRot} 105 130)`}>
              <rect x="52" y="126" width="96" height="9" rx="4" fill="#334155" />
              {/* Torso */}
              <line x1="64" y1="120" x2="118" y2="120" stroke="#94a3b8" strokeWidth="11" strokeLinecap="round" />
              <circle cx="52" cy="116" r="10" fill="#cbd5e1" />
              <circle cx="80" cy="116" r={6 + p * 2} fill="#34d399" opacity={0.45 + p * 0.45} />
            </g>
            <rect x="64" y="135" width="8" height="33" fill="#232838" />
            <rect x="134" y="135" width="8" height="33" fill="#232838" />
            {/* Legs */}
            <line x1="120" y1="124" x2="152" y2="132" stroke="#64748b" strokeWidth="8" strokeLinecap="round" />
            <line x1="152" y1="132" x2="154" y2="165" stroke="#64748b" strokeWidth="7" strokeLinecap="round" />
            {/* Arms + Bar */}
            <line x1={isIncline ? 76 : 82} y1={isIncline ? 104 : 116} x2={82} y2={barY} stroke="#e2e8f0" strokeWidth="7" strokeLinecap="round" />
            <circle cx={82} cy={barY} r="10" fill="#34d399" stroke="#090a0f" strokeWidth="2.5" />
            <circle cx={82} cy={barY} r="3.5" fill="#090a0f" />
            {/* Motion arrow */}
            <path d="M108 106 L108 64 M103 70 L108 64 L113 70" stroke="#34d399" strokeWidth="2" fill="none" opacity="0.8" />
          </g>
        );
      }

      case 'pec_deck': {
        const angle = (1 - p) * 44;
        return (
          <g>
            <text x="110" y="24" textAnchor="middle" fill="#64748b" fontSize="9">Üstten Görünüm</text>
            {/* Back pad */}
            <rect x="92" y="114" width="36" height="12" rx="4" fill="#334155" />
            {/* Head & torso */}
            <circle cx="110" cy="106" r="11" fill="#cbd5e1" />
            <ellipse cx="110" cy="96" rx="22" ry="12" fill="#34d399" opacity={0.3 + p * 0.55} />
            {/* Left arm */}
            <line x1="88" y1="100" x2={106 - angle * 0.9} y2={58 + (1 - p) * 26} stroke="#e2e8f0" strokeWidth="8" strokeLinecap="round" />
            <circle cx={106 - angle * 0.9} cy={58 + (1 - p) * 26} r="5.5" fill="#34d399" />
            {/* Right arm */}
            <line x1="132" y1="100" x2={114 + angle * 0.9} y2={58 + (1 - p) * 26} stroke="#e2e8f0" strokeWidth="8" strokeLinecap="round" />
            <circle cx={114 + angle * 0.9} cy={58 + (1 - p) * 26} r="5.5" fill="#34d399" />
            {/* Curved arrows */}
            <path d="M56 76 Q74 52 96 52" stroke="#34d399" strokeWidth="1.8" fill="none" strokeDasharray="3 2" />
            <path d="M164 76 Q146 52 124 52" stroke="#34d399" strokeWidth="1.8" fill="none" strokeDasharray="3 2" />
          </g>
        );
      }

      case 'dips': {
        const drop = (1 - p) * 28;
        return (
          <g>
            {/* Parallel bars */}
            <rect x="64" y="102" width="12" height="66" rx="4" fill="#334155" />
            <rect x="144" y="102" width="12" height="66" rx="4" fill="#334155" />
            <line x1="56" y1="102" x2="164" y2="102" stroke="#64748b" strokeWidth="5" strokeLinecap="round" />
            {/* Body dipping */}
            <circle cx="110" cy={50 + drop} r="10" fill="#cbd5e1" />
            <rect x="96" y={62 + drop} width="28" height="44" rx="10" fill="#94a3b8" />
            {/* Chest & triceps glow */}
            <ellipse cx="110" cy={78 + drop} rx="12" ry="7" fill="#34d399" opacity={0.4 + p * 0.5} />
            {/* Arms gripping bars */}
            <polyline points={`96,${68 + drop} 80,${82 + drop * 0.45} 78,102`} fill="none" stroke="#e2e8f0" strokeWidth="6.5" strokeLinecap="round" strokeLinejoin="round" />
            <polyline points={`124,${68 + drop} 140,${82 + drop * 0.45} 142,102`} fill="none" stroke="#e2e8f0" strokeWidth="6.5" strokeLinecap="round" strokeLinejoin="round" />
            {/* Bent legs */}
            <line x1="104" y1={106 + drop} x2="104" y2={136 + drop * 0.6} stroke="#64748b" strokeWidth="7.5" strokeLinecap="round" />
            <line x1="116" y1={106 + drop} x2="116" y2={136 + drop * 0.6} stroke="#64748b" strokeWidth="7.5" strokeLinecap="round" />
            <path d="M174 114 L174 74 M169 80 L174 74 L179 80" stroke="#34d399" strokeWidth="2" fill="none" />
          </g>
        );
      }

      case 'lat_pulldown':
      case 'pullup': {
        const pull = p * 44;
        const barY = animationType === 'pullup' ? 40 : 48 + pull;
        const bodyY = animationType === 'pullup' ? 98 - pull * 0.72 : 98;
        return (
          <g>
            {/* Rig */}
            <line x1="40" y1="30" x2="180" y2="30" stroke="#334155" strokeWidth="5" strokeLinecap="round" />
            <line x1="100" y1="30" x2="100" y2={barY} stroke="#64748b" strokeWidth="2.5" />
            {animationType === 'lat_pulldown' && (
              <rect x="64" y="138" width="72" height="8" rx="3" fill="#232838" />
            )}
            {/* Bar */}
            <line x1="56" y1={barY} x2="144" y2={barY} stroke="#34d399" strokeWidth="5" strokeLinecap="round" />
            {/* Body */}
            <circle cx="100" cy={bodyY - 12} r="10" fill="#cbd5e1" />
            <rect x="86" y={bodyY} width="28" height="44" rx="10" fill="#64748b" />
            {/* Lat glow */}
            <ellipse cx="86" cy={bodyY + 18} rx="5" ry="14" fill="#34d399" opacity={0.35 + p * 0.55} />
            <ellipse cx="114" cy={bodyY + 18} rx="5" ry="14" fill="#34d399" opacity={0.35 + p * 0.55} />
            {/* Arms */}
            <polyline points={`86,${bodyY + 4} ${68 - (1 - p) * 6},${(barY + bodyY) / 2 + 6} 66,${barY}`} fill="none" stroke="#e2e8f0" strokeWidth="6.5" strokeLinecap="round" strokeLinejoin="round" />
            <polyline points={`114,${bodyY + 4} ${132 + (1 - p) * 6},${(barY + bodyY) / 2 + 6} 134,${barY}`} fill="none" stroke="#e2e8f0" strokeWidth="6.5" strokeLinecap="round" strokeLinejoin="round" />
            {/* Legs */}
            <line x1="92" y1={bodyY + 44} x2="90" y2={bodyY + 72} stroke="#475569" strokeWidth="7" strokeLinecap="round" />
            <line x1="108" y1={bodyY + 44} x2="110" y2={bodyY + 72} stroke="#475569" strokeWidth="7" strokeLinecap="round" />
          </g>
        );
      }

      case 'cable_row':
      case 'row_machine':
      case 'face_pull': {
        const pull = p * 34;
        const cableY = animationType === 'face_pull' ? 68 : 96;
        return (
          <g>
            {/* Pulley tower */}
            <rect x="30" y="34" width="12" height="134" rx="4" fill="#232838" />
            <line x1="20" y1="168" x2="200" y2="168" stroke="#2d3448" strokeWidth="3" />
            {/* Cable */}
            <line x1="42" y1={cableY} x2={98 + pull} y2={cableY} stroke="#34d399" strokeWidth="2.5" strokeDasharray={animationType === 'face_pull' ? '4 2' : undefined} />
            {/* Person */}
            <circle cx="132" cy="64" r="10" fill="#cbd5e1" />
            <line x1="130" y1="74" x2="128" y2="126" stroke="#94a3b8" strokeWidth="11" strokeLinecap="round" />
            {/* Back highlight */}
            <ellipse cx="136" cy="96" rx="5" ry="14" fill="#34d399" opacity={0.35 + p * 0.55} />
            {/* Legs */}
            <line x1="128" y1="126" x2="82" y2="136" stroke="#64748b" strokeWidth="8" strokeLinecap="round" />
            <line x1="82" y1="136" x2="62" y2="164" stroke="#64748b" strokeWidth="7" strokeLinecap="round" />
            {/* Arm pulling back */}
            <polyline points={`128,84 ${124 + pull * 0.65},${cableY + 8} ${98 + pull},${cableY}`} fill="none" stroke="#e2e8f0" strokeWidth="6.5" strokeLinecap="round" strokeLinejoin="round" />
            <circle cx={98 + pull} cy={cableY} r="5" fill="#34d399" />
            {/* Arrow */}
            <path d="M160 96 L184 96 M178 91 L184 96 L178 101" stroke="#34d399" strokeWidth="2" fill="none" />
          </g>
        );
      }

      case 'barbell_row': {
        const pull = p * 34;
        return (
          <g>
            <line x1="20" y1="168" x2="200" y2="168" stroke="#2d3448" strokeWidth="3" />
            {/* Legs hinged */}
            <line x1="100" y1="164" x2="88" y2="130" stroke="#64748b" strokeWidth="8" strokeLinecap="round" />
            <line x1="88" y1="130" x2="78" y2="98" stroke="#64748b" strokeWidth="9" strokeLinecap="round" />
            {/* Torso 45 deg */}
            <line x1="78" y1="98" x2="128" y2="70" stroke="#94a3b8" strokeWidth="11" strokeLinecap="round" />
            <circle cx="138" cy="64" r="9.5" fill="#cbd5e1" />
            {/* Lat glow */}
            <circle cx="106" cy="78" r={6 + p * 2} fill="#34d399" opacity={0.4 + p * 0.5} />
            {/* Arm pulling up */}
            <line x1="122" y1="74" x2="120" y2={136 - pull} stroke="#e2e8f0" strokeWidth="6.5" strokeLinecap="round" />
            {/* Barbell plate */}
            <circle cx="120" cy={136 - pull} r="10" fill="#34d399" stroke="#090a0f" strokeWidth="2.5" />
            <circle cx="120" cy={136 - pull} r="3" fill="#090a0f" />
            <path d="M150 132 L150 98 M145 104 L150 98 L155 104" stroke="#34d399" strokeWidth="2" fill="none" />
          </g>
        );
      }

      case 'squat': {
        const drop = (1 - p) * 34;
        const hipX = 104 - (1 - p) * 14;
        const hipY = 102 + drop;
        const shX = 108 - (1 - p) * 6;
        const shY = 58 + drop;
        return (
          <g>
            <line x1="20" y1="168" x2="200" y2="168" stroke="#2d3448" strokeWidth="3" />
            {/* Legs */}
            <line x1="112" y1="165" x2={122 + (1 - p) * 12} y2={134 + drop * 0.25} stroke="#94a3b8" strokeWidth="8.5" strokeLinecap="round" />
            <line x1={122 + (1 - p) * 12} y1={134 + drop * 0.25} x2={hipX} y2={hipY} stroke="#94a3b8" strokeWidth="9.5" strokeLinecap="round" />
            {/* Quad glow */}
            <circle cx={114 + (1 - p) * 6} cy={120 + drop * 0.55} r="7" fill="#34d399" opacity={0.35 + (1 - p) * 0.55} />
            {/* Torso */}
            <line x1={hipX} y1={hipY} x2={shX} y2={shY} stroke="#cbd5e1" strokeWidth="11" strokeLinecap="round" />
            <circle cx={shX + 2} cy={shY - 12} r="9.5" fill="#cbd5e1" />
            {/* Barbell */}
            <circle cx={shX - 2} cy={shY + 1} r="10" fill="#34d399" stroke="#090a0f" strokeWidth="2.5" />
            <circle cx={shX - 2} cy={shY + 1} r="3" fill="#090a0f" />
            {/* Depth guide line */}
            <line x1="58" y1="136" x2="152" y2="136" stroke="#34d399" strokeWidth="1" strokeDasharray="3 3" opacity="0.4" />
          </g>
        );
      }

      case 'leg_press': {
        const push = p * 30;
        return (
          <g>
            {/* 45 deg rails */}
            <line x1="88" y1="126" x2="176" y2="40" stroke="#334155" strokeWidth="6" strokeLinecap="round" />
            {/* Backrest */}
            <line x1="54" y1="90" x2="86" y2="138" stroke="#475569" strokeWidth="9" strokeLinecap="round" />
            <circle cx="52" cy="76" r="9.5" fill="#cbd5e1" />
            <line x1="56" y1="88" x2="82" y2="128" stroke="#94a3b8" strokeWidth="10" strokeLinecap="round" />
            {/* Platform & Legs */}
            <g transform={`translate(${push * 0.72}, ${-push * 0.72})`}>
              <line x1="128" y1="48" x2="152" y2="74" stroke="#34d399" strokeWidth="7" strokeLinecap="round" />
              <circle cx="130" cy="40" r="8" fill="#fb923c" />
            </g>
            <polyline points={`82,128 ${106 + push * 0.2},${92 - push * 0.15} ${138 + push * 0.72},${64 - push * 0.72}`} fill="none" stroke="#e2e8f0" strokeWidth="8.5" strokeLinecap="round" strokeLinejoin="round" />
            <circle cx={104 + push * 0.25} cy={104 - push * 0.2} r="6.5" fill="#34d399" opacity="0.65" />
          </g>
        );
      }

      case 'leg_extension':
      case 'leg_curl': {
        const isExt = animationType === 'leg_extension';
        const swing = isExt ? -p * 74 : p * 72;
        const baseAngle = isExt ? 90 : 12;
        const rad = ((baseAngle + swing) * Math.PI) / 180;
        const ankleX = 116 + Math.cos(rad) * 44;
        const ankleY = 122 + Math.sin(rad) * 44;
        return (
          <g>
            <rect x="64" y="72" width="10" height="58" rx="4" fill="#334155" />
            <rect x="68" y="118" width="52" height="10" rx="4" fill="#334155" />
            {/* Pivot */}
            <circle cx="116" cy="122" r="6" fill="#475569" stroke="#34d399" strokeWidth="2" />
            {/* Person */}
            <circle cx="80" cy="60" r="9.5" fill="#cbd5e1" />
            <line x1="80" y1="70" x2="80" y2="116" stroke="#94a3b8" strokeWidth="10" strokeLinecap="round" />
            <line x1="80" y1="116" x2="116" y2="122" stroke="#94a3b8" strokeWidth="9" strokeLinecap="round" />
            {/* Target muscle glow */}
            <circle cx="98" cy={isExt ? 112 : 126} r="6.5" fill="#34d399" opacity={0.4 + p * 0.55} />
            {/* Lower leg */}
            <line x1="116" y1="122" x2={ankleX} y2={ankleY} stroke="#e2e8f0" strokeWidth="8" strokeLinecap="round" />
            <circle cx={ankleX} cy={ankleY} r="5.5" fill="#34d399" />
          </g>
        );
      }

      case 'rdl': {
        const hinge = (1 - p) * 68;
        const shX = 104 + Math.sin((hinge * Math.PI) / 180) * 52;
        const shY = 108 - Math.cos((hinge * Math.PI) / 180) * 52;
        return (
          <g>
            <line x1="20" y1="168" x2="200" y2="168" stroke="#2d3448" strokeWidth="3" />
            <line x1="106" y1="165" x2={104 - (1 - p) * 14} y2="108" stroke="#94a3b8" strokeWidth="9" strokeLinecap="round" />
            <circle cx={96 - (1 - p) * 8} cy="126" r="7" fill="#34d399" opacity={0.35 + (1 - p) * 0.6} />
            <line x1={104 - (1 - p) * 14} y1="108" x2={shX} y2={shY} stroke="#cbd5e1" strokeWidth="10.5" strokeLinecap="round" />
            <circle cx={shX + 4} cy={shY - 11} r="9" fill="#cbd5e1" />
            {/* Bar staying close to legs */}
            <line x1={shX} y1={shY + 4} x2={shX - 2} y2={shY + 48} stroke="#e2e8f0" strokeWidth="6" strokeLinecap="round" />
            <circle cx={shX - 2} cy={shY + 48} r="9.5" fill="#34d399" stroke="#090a0f" strokeWidth="2.5" />
          </g>
        );
      }

      case 'hip_thrust': {
        const lift = p * 26;
        return (
          <g>
            <line x1="20" y1="168" x2="200" y2="168" stroke="#2d3448" strokeWidth="3" />
            <rect x="44" y="122" width="38" height="46" rx="4" fill="#334155" />
            <circle cx="64" cy="108" r="9.5" fill="#cbd5e1" />
            <line x1="74" y1="118" x2="114" y2={144 - lift} stroke="#94a3b8" strokeWidth="11" strokeLinecap="round" />
            <circle cx="114" cy={144 - lift} r="7.5" fill="#34d399" opacity={0.4 + p * 0.55} />
            <line x1="114" y1={144 - lift} x2="150" y2={132 - lift * 0.4} stroke="#94a3b8" strokeWidth="9" strokeLinecap="round" />
            <line x1="150" y1={132 - lift * 0.4} x2="154" y2="165" stroke="#64748b" strokeWidth="8" strokeLinecap="round" />
            {/* Bar pad on hips */}
            <circle cx="114" cy={136 - lift} r="9.5" fill="#34d399" stroke="#090a0f" strokeWidth="2.5" />
          </g>
        );
      }

      case 'calf_raise': {
        const lift = p * 18;
        return (
          <g>
            <rect x="78" y="152" width="64" height="16" rx="3" fill="#334155" />
            <line x1="110" y1="152" x2="110" y2={106 - lift} stroke="#94a3b8" strokeWidth="9" strokeLinecap="round" />
            <circle cx="110" cy={134 - lift * 0.5} r="7" fill="#34d399" opacity={0.4 + p * 0.55} />
            <line x1="110" y1={106 - lift} x2="110" y2={58 - lift} stroke="#cbd5e1" strokeWidth="11" strokeLinecap="round" />
            <circle cx="110" cy={44 - lift} r="9.5" fill="#cbd5e1" />
            {/* Shoulder pads */}
            <rect x="94" y={49 - lift} width="32" height="9" rx="4" fill="#fb923c" />
            <path d="M148 124 L148 86 M143 92 L148 86 L153 92" stroke="#34d399" strokeWidth="2" fill="none" />
          </g>
        );
      }

      case 'shoulder_press': {
        const push = p * 42;
        return (
          <g>
            <rect x="96" y="128" width="28" height="38" rx="4" fill="#334155" />
            <circle cx="110" cy="70" r="10" fill="#cbd5e1" />
            <rect x="96" y="82" width="28" height="48" rx="8" fill="#64748b" />
            <circle cx="94" cy="88" r="6.5" fill="#34d399" opacity={0.4 + p * 0.55} />
            <circle cx="126" cy="88" r="6.5" fill="#34d399" opacity={0.4 + p * 0.55} />
            {/* Arms */}
            <polyline points={`94,88 74,${92 - push * 0.5} 78,${74 - push}`} fill="none" stroke="#e2e8f0" strokeWidth="6.5" strokeLinecap="round" strokeLinejoin="round" />
            <polyline points={`126,88 146,${92 - push * 0.5} 142,${74 - push}`} fill="none" stroke="#e2e8f0" strokeWidth="6.5" strokeLinecap="round" strokeLinejoin="round" />
            <circle cx="78" cy={72 - push} r="6.5" fill="#34d399" />
            <circle cx="142" cy={72 - push} r="6.5" fill="#34d399" />
          </g>
        );
      }

      case 'lateral_raise': {
        const rad = ((15 + p * 74) * Math.PI) / 180;
        const lx = 94 - Math.sin(rad) * 44;
        const ly = 84 + Math.cos(rad) * 44;
        const rx = 126 + Math.sin(rad) * 44;
        const ry = 84 + Math.cos(rad) * 44;
        return (
          <g>
            <circle cx="110" cy="60" r="10" fill="#cbd5e1" />
            <rect x="95" y="74" width="30" height="54" rx="9" fill="#64748b" />
            <circle cx="94" cy="80" r="7" fill="#34d399" opacity={0.35 + p * 0.6} />
            <circle cx="126" cy="80" r="7" fill="#34d399" opacity={0.35 + p * 0.6} />
            <line x1="94" y1="84" x2={lx} y2={ly} stroke="#e2e8f0" strokeWidth="6.5" strokeLinecap="round" />
            <line x1="126" y1="84" x2={rx} y2={ry} stroke="#e2e8f0" strokeWidth="6.5" strokeLinecap="round" />
            <circle cx={lx} cy={ly} r="5.5" fill="#34d399" />
            <circle cx={rx} cy={ry} r="5.5" fill="#34d399" />
            <line x1="100" y1="128" x2="98" y2="165" stroke="#475569" strokeWidth="7.5" strokeLinecap="round" />
            <line x1="120" y1="128" x2="122" y2="165" stroke="#475569" strokeWidth="7.5" strokeLinecap="round" />
          </g>
        );
      }

      case 'bicep_curl':
      case 'triceps_pushdown': {
        const isTriceps = animationType === 'triceps_pushdown';
        const rad = isTriceps ? ((-55 + p * 125) * Math.PI) / 180 : ((85 - p * 145) * Math.PI) / 180;
        const hx = 108 + Math.cos(rad) * 34;
        const hy = 106 + Math.sin(rad) * 34;
        return (
          <g>
            {isTriceps && <line x1="138" y1="24" x2={hx} y2={hy} stroke="#34d399" strokeWidth="2.5" strokeDasharray="3 2" />}
            <circle cx="98" cy="54" r="10" fill="#cbd5e1" />
            <line x1="98" y1="64" x2="98" y2="130" stroke="#64748b" strokeWidth="14" strokeLinecap="round" />
            <line x1="98" y1="130" x2="98" y2="166" stroke="#475569" strokeWidth="9" strokeLinecap="round" />
            {/* Upper arm fixed */}
            <line x1="102" y1="74" x2="108" y2="106" stroke="#94a3b8" strokeWidth="8" strokeLinecap="round" />
            <circle cx={isTriceps ? 98 : 112} cy="88" r="6" fill="#34d399" opacity={0.4 + p * 0.55} />
            {/* Moving forearm */}
            <line x1="108" y1="106" x2={hx} y2={hy} stroke="#e2e8f0" strokeWidth="7" strokeLinecap="round" />
            <circle cx={hx} cy={hy} r="6.5" fill="#34d399" />
          </g>
        );
      }

      case 'cable_crunch':
      case 'leg_raise':
      case 'plank':
      default: {
        if (animationType === 'plank') {
          const glow = 0.45 + p * 0.45;
          return (
            <g>
              <line x1="20" y1="146" x2="200" y2="146" stroke="#2d3448" strokeWidth="3" />
              <line x1="56" y1="142" x2="58" y2="112" stroke="#e2e8f0" strokeWidth="7" strokeLinecap="round" />
              <line x1="58" y1="112" x2="164" y2="142" stroke="#94a3b8" strokeWidth="11" strokeLinecap="round" />
              <circle cx="46" cy="106" r="9" fill="#cbd5e1" />
              <ellipse cx="104" cy="126" rx="18" ry="6" fill="#34d399" opacity={glow} transform="rotate(15 104 126)" />
              <text x="110" y="76" textAnchor="middle" fill="#34d399" fontSize="11" fontWeight="600">İzometrik Gerilim</text>
            </g>
          );
        }
        const crunch = p * 34;
        return (
          <g>
            <line x1="20" y1="168" x2="200" y2="168" stroke="#2d3448" strokeWidth="3" />
            <circle cx="110" cy={56 + crunch * 0.25} r="9.5" fill="#cbd5e1" />
            <line x1="110" y1={66 + crunch * 0.25} x2="108" y2="114" stroke="#94a3b8" strokeWidth="10" strokeLinecap="round" />
            <circle cx="112" cy="102" r="7" fill="#34d399" opacity={0.4 + p * 0.55} />
            {/* Legs raising */}
            <line x1="108" y1="114" x2={114 + p * 34} y2={156 - crunch * 1.4} stroke="#e2e8f0" strokeWidth="8.5" strokeLinecap="round" />
            <path d="M148 142 Q160 118 148 96" stroke="#34d399" strokeWidth="2" fill="none" />
          </g>
        );
      }
    }
  };

  return (
    <div className={`relative overflow-hidden rounded-2xl border border-[#232736] bg-[#0c0e15] ${compact ? 'p-2' : 'p-3'}`}>
      <svg viewBox="0 0 220 185" className={`w-full ${compact ? 'max-h-[140px]' : 'max-h-[210px]'}`}>
        <defs>
          <radialGradient id="animGlow" cx="50%" cy="50%" r="55%">
            <stop offset="0%" stopColor="#34d399" stopOpacity="0.11" />
            <stop offset="100%" stopColor="#090a0f" stopOpacity="0" />
          </radialGradient>
        </defs>
        <rect width="220" height="185" fill="url(#animGlow)" />
        {renderScene()}
      </svg>

      <div className="mt-1 flex items-center justify-between px-1">
        <span className="text-[10px] font-medium uppercase tracking-wider text-slate-500">
          Form Animasyonu
        </span>
        <div className="flex items-center gap-1.5">
          <button
            type="button"
            onClick={() => setSlowMo((s) => !s)}
            className={`rounded-md px-2 py-0.5 text-[10px] font-semibold transition ${
              slowMo
                ? 'bg-emerald-500/20 text-emerald-300 border border-emerald-500/40'
                : 'bg-[#181b26] text-slate-400 border border-[#232736] hover:text-slate-200'
            }`}
          >
            {slowMo ? '0.5× Yavaş' : '1× Normal'}
          </button>
          <button
            type="button"
            onClick={() => setPlaying((v) => !v)}
            className="flex h-6 w-6 items-center justify-center rounded-md border border-[#232736] bg-[#181b26] text-slate-300 hover:bg-[#232736]"
            title={playing ? 'Duraklat' : 'Oynat'}
          >
            {playing ? <Pause className="h-3 w-3" /> : <Play className="h-3 w-3" />}
          </button>
        </div>
      </div>
    </div>
  );
};
