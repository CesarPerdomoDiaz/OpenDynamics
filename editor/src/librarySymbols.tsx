// Drawings for the blocks of the electrical library, by the names that its package gives them. A name without a
// drawing shows the title of the block.
import type { ReactNode } from 'react'
import { Frac, line, machine, round } from './drawing'

const text = (s: ReactNode) => <span className="sym-text">{s}</span>
const small = (s: ReactNode) => <span className="sym-text small">{s}</span>
const axes = <path d="M4 3v17h17" className="faint" />
/** What a controller makes out of what. */
const from = (a: string, b: string) =>
  text(
    <>
      <i>{a}</i> → <i>{b}</i>
    </>,
  )

export const librarySymbols: Record<string, ReactNode> = {
  // pulses
  pulses: line('M2 18h2V7h1.500v11H9V7h5v11h3.500V7H19v11h3'),
  gate_driver: line('M7 5l11 7-11 7zM1 12h6M18 12h5', <path d="M9 14h1.500v-4H13" className="faint" />),
  position_gates: line(
    'M2 12h6M8 12l7-6M17.500 5H22M17.500 12H22M17.500 19H22',
    <circle cx="8" cy="12" r="1.500" className="solid" />,
  ),
  programmed_signal: line(
    'M4 17h3l4-10h4l2 6h4',
    <>
      {axes}
      <g className="solid">
        {[
          [7, 17],
          [11, 7],
          [15, 7],
          [17, 13],
        ].map(([x, y]) => (
          <circle key={x} cx={x} cy={y} r="1.300" />
        ))}
      </g>
    </>,
  ),
  // transforms and measurements
  transform: line(
    'M5 19V5M3 7l2-2 2 2M5 19h14M17 17l2 2-2 2',
    <path d="M5 19L16 9M12.500 9H16v3.500M13 19a8 8 0 00-2-5.500" className="faint" />,
  ),
  average: line(
    'M3 12h18',
    <path d="M3 12c1.500-8 3-8 4.500 0s3 8 4.500 0 3-8 4.500 0 3 8 4.500 0" className="faint" />,
  ),
  rms: small('RMS'),
  distortion: small('THD'),
  pll: small('PLL'),
  harmonics: line('M6 20V5M10.500 20v-8M15 20v-5M19.500 20v-2.500', <path d="M3 20h19" className="faint" />),
  power: line('M4 18h16V6zM16.500 18v-3.500H20', <path d="M7.500 18a4 4 0 00-.7-2" className="faint" />),
  sequence: line(
    'M12 13V4M10 6l2-2 2 2M12 13l7.500 4.500M17 18.300l2.500-.8-.6-2.600M12 13l-7.500 4.500M5 15l-.5 2.500 2.500.8',
    <path d="M15.500 5.500a8 8 0 014.300 5.500" className="faint" />,
  ),
  machine_measurement: line(
    'M3.500 17a8.500 8.500 0 0117 0zM12 17l4-6',
    <path d="M12 8.500v2M6 11l1.500 1.300M18 11l-1.500 1.300" className="faint" />,
  ),
  slip: small(<Frac a="ω₀ − ω" b="ω₀" />),
  // machines
  shaft: line(
    'M1 10h6v4H1zM7 5h10v14H7zM17 10h6v4h-6z',
    <path d="M9.500 5v14M14.500 5v14" className="faint" />,
  ),
  brushless: machine(<path d="M14 24l2.500-5h4l5 10h4l4.500-5" />),
  hybrid_excitation: machine(
    <>
      <path d="M15 19.500v9M33 19.500v9" className="heavy" />
      <path d="M19 28V21h2v7h2v-7h2v7h2v-7h2v7" />
    </>,
  ),
  // control of machines
  current_controller: from('i', 'v'),
  speed_controller: from('ω', 'T'),
  current_reference: from('T', 'i'),
  torque_estimator: from('i', 'T'),
  scalar_control: text(
    <>
      <i>V</i>/<i>f</i>
    </>,
  ),
  flux_observer: text(<i>ψ̂</i>),
  field_oriented_control: line(
    'M4 20L18 14M14.500 13.300l3.500.7-1.800 3M4 20L9 5M6.300 7.200L9 5l1.500 3.200',
    <>
      <path d="M4 20l12-14M12.500 7L16 6v3.500" className="accent" />
    </>,
  ),
  voltage_limiter: line(
    round(12, 12, 8.5) + 'M12 12l6-6M15 6h3v3',
    <path d="M18 6l3.500-3.500" className="faint" />,
  ),
  six_step: line(
    'M7.500 4h9L21 12l-4.500 8h-9L3 12z',
    <path d="M7.500 4l9 16M16.500 4l-9 16M3 12h18" className="faint" />,
  ),
  hysteresis: line('M3 14l3-7 2 8 3-9 2 9 3-8 2 8 3-7', <path d="M3 5h18M3 17h18" className="faint" />),
  // pieces and controllers of power stations
  lead_lag: small(<Frac a="1 + sT₁" b="1 + sT₂" />),
  integrator: text(<Frac a="1" b={<i>s</i>} />),
  washout: line('M4 5c2 9 6 12.500 17 13', axes),
  gate: line('M2 7h7l5 5M2 17h7l5-5M14 12h8M19 9l3 3-3 3'),
  exciter: line('M2 12h3M5 7v10l7-5zM12 7v10M12 12h2M14 12c0-4 3.500-4 3.500 0 0-4 3.500-4 3.500 0M21 12h2'),
  stabiliser: line(
    'M4 12c1-9 2.500-9 4 0s2.500 7 4 0 2.500-4.500 4 0 2 2 5 0',
    <path d="M3 12h19" className="faint" />,
  ),
  governor: line(
    'M12 2v20M12 4l-6 8 6 5 6-5z',
    <g className="solid">
      <circle cx="6" cy="12" r="2.200" />
      <circle cx="18" cy="12" r="2.200" />
    </g>,
  ),
  // a circuit as one block
  circuit: line(
    'M5 8V5h4l1-2 2 4 2-4 1 2h4v14H5v-3M5 8a4 4 0 100 8 4 4 0 000-8',
    <circle cx="19" cy="12" r="1.500" className="solid" />,
  ),
}
