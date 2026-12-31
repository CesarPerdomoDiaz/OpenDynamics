// Drawings for the blocks of the electrical library, by the names that its package gives them. A name without a
// drawing shows the title of the block.
import type { ReactNode } from 'react'
import { Frac, big, line, machine, round, spokes } from './drawing'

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

/** A source inside a diamond, and what it listens to: a voltage or a current. */
const controlled = (d: string, by: 'V' | 'I') =>
  line(
    `M12 3l6 9-6 9-6-9zM12 0v3M12 21v3${d}`,
    <path d={by === 'V' ? 'M0 6h2M1 5v2M0 18h2' : 'M1 4v16M-.500 14L1 16.500 2.500 14'} className="faint" />,
  )
/** A converter described by the mean values over its pulses. */
const mean = (d: string) => line(`M3 4h18v16H3zM3 20L21 4${d}`, <path d="M8 1.500h8" className="faint" />)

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
  dc_motor: big(
    round(24, 24, 21) + round(24, 24, 11),
    <>
      <path d="M8.500 18v12M39.500 18v12" className="heavy" />
      <path d="M13 24h-3M38 24h-3M24 13v22M14.500 18.500l19 11M14.500 29.500l19-11" className="faint" />
    </>,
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
  // logic, time and filters
  change: line(
    'M3 18h7V7h11M10 2.500v2M10 20.500v2',
    <circle cx="10" cy="12.500" r="1.700" className="solid" />,
  ),
  counter: line('M3 6h4M5 6v12M3 18h4M10 6h4v6h-4v6h4M17 6h4v12h-4M18 12h3'),
  flip_flop: line(
    'M6 3h12v18H6zM2 7.500h4M2 16.500h4M18 7.500h4',
    <path
      d="M12 6H9.500v1.700H12v1.600H9.500M9.500 18v-3.500H12v1.700H9.500l2.500 1.800"
      className="faint"
    />,
  ),
  monostable: line(
    'M3 18h5V7h8v11h5',
    <path d="M8 3.500h8M10 1.800L8 3.500l2 1.700M14 1.800l2 1.700-2 1.700" className="faint" />,
  ),
  on_off_delay: line('M3 21h7v-6h9v6h2', <path d="M3 9h3V3h9v6h6M6 9v6M15 9v6" className="faint" />),
  sample_and_hold: line(
    'M4 16h4v-5h4V7h4v3h5',
    <>
      {axes}
      <path d="M4 18c4-3 6-13 11-12 3 .6 4 3 6 4.500" className="faint" />
    </>,
  ),
  shift_register: line('M2 8h20v8H2zM7 8v8M12 8v8M17 8v8M6 4h11M14.500 2L17 4l-2.500 2'),
  stairs: line('M4 19h4v-4h4v-4h4V7h5', axes),
  second_order_filter: line('M4 10h6c3 0 3-4 5-4s2 6 5 13', axes),
  variable_low_pass: line(
    'M4 8h7c4 0 5 5 7 11',
    <>
      {axes}
      <path d="M8.500 21L19 3.500M16 4l3-.5.5 3" className="faint" />
    </>,
  ),
  wrapped_integrator: line('M3 19L9 5v14l6-14v14l6-14'),
  // controllers
  adaptive_controller: line('M7 9h10v8H7zM2 13h5M17 13h5M4 21L20 4M16.500 4.500L20 4l-.500 3.500'),
  rst_controller: small(
    <>
      <i>R</i> <i>S</i> <i>T</i>
    </>,
  ),
  sliding_mode_controller: line(
    'M20 4c-6 0-9 3-9.500 6l2 1-3 1.500 2 1-3 1.500 1.500 1L4 20',
    <path d="M7 3l9 18" className="faint" />,
  ),
  smith_predictor: line(
    'M4 17h4c3 0 3-9 8-9h5',
    <>
      {axes}
      <path d="M4 17h9c3 0 3-9 6-9" className="faint" />
    </>,
  ),
  voltage_controller: from('v', 'i'),
  voltage_control: from('v', 'i'),
  direct_torque_control: line(
    round(12, 12, 8.5) + 'M12 12l5-4.500M14 7l3 .5-.300 3',
    <path d="M12 3.500v17M4.600 7.700l14.800 8.600M4.600 16.300l14.800-8.600" className="faint" />,
  ),
  // sources
  three_phase_sine: line(
    'M3 12c1.500-9 4.500-9 6 0s4.500 9 6 0 4.500-9 6 0',
    <path
      d="M3 6.800c3-3 4 5.200 5 8.200s3 4 5 0 2-9 5-9c1.500 0 2.500 2 3 4M3 17.200c3 3 4-5.200 5-8.200s3-4 5 0 2 9 5 9c1.500 0 2.500-2 3-4"
      className="faint"
    />,
  ),
  programmed_three_phase: line(
    'M2 12c1-9 2.500-9 3.500 0s2.500 9 3.500 0c1-4 2-4 3 0s2 4 3 0c1-9 2.500-9 3.500 0s2.500 9 3.500 0',
    <path d="M2 4.500h7l1 3.500h5l1-3.500h6" className="faint" />,
  ),
  solar_array: line(
    'M4 20l3-10h10l3 10zM10.300 10l-1 10M13.700 10l1 10M5.500 15h13',
    <path d="M12 1.500v3M6 3l1.500 2.500M18 3l-1.500 2.500" className="faint" />,
  ),
  battery: line('M2 12h7M9 5v14M13 8.500v7M13 12h9M3 5.500h4M5 3.500v4'),
  supercapacitor: line(
    'M2 12h7M9 5v14M15 5c-3 4-3 10 0 14M12.800 12H22',
    <path d="M4 5h2M5 4v2" className="faint" />,
  ),
  fuel_cell: line(
    'M5 4h14v16H5zM10 4v16M14 4v16M1.500 8H5M19 8h3.500',
    <path d="M12 7v.1M12 10.300v.1M12 13.700v.1M12 17v.1" className="heavy" />,
  ),
  electrolyser: line(
    'M4 7v13h16V7M8 3v12M16 3v12',
    <>
      <path d="M4 10h16" className="faint" />
      <path d={round(10.7, 13, 0.8) + round(11, 8, 0.8) + round(18, 13.5, 0.8) + round(18.2, 8, 0.8)} />
    </>,
  ),
  controlled_load: line('M12 2v4M8 6h8v11H8zM12 17v5M4 18L20 4.500M16.500 4.700l3.500-.2-.8 3.300'),
  // protection
  fuse: line('M1 12h22M5 8h14v8H5z'),
  relay_contact: line('M3 6h6v12H3zM3 15l6-6M13 19h2l6-8M13 5h3', <path d="M9 12h7" className="faint" />),
  // power stations and grids
  synchronous_machine: machine(<path d="M20 20v-8.500h8V20h8.500v8H28v8.500h-8V28h-8.500v-8z" />),
  meter: line(
    round(12, 12, 8.5) + 'M12 15l4-6.500',
    <path d="M6.500 11.500l1.500.5M12 6.500V8M17.500 11.500l-1.500.5" className="faint" />,
  ),
  network: line(
    'M5 5.500v6M19 5.500v6M12 16v5.500M5 8.500h14M5 10l7 8.500 7-8.500',
    <g className="solid">
      <circle cx="5" cy="8.500" r="1.400" />
      <circle cx="19" cy="8.500" r="1.400" />
      <circle cx="12" cy="18.500" r="1.400" />
    </g>,
  ),
  // parts of circuits: two pins, drawn between their wires
  voltage_source: line(
    'M1 12h4M19 12h4M12 5a7 7 0 100 14 7 7 0 000-14M7.500 12h3M9 10.500v3M14 12h3',
    <path d="M12 0v5" className="faint" />,
  ),
  current_source: line(
    'M1 12h4M19 12h4M12 5a7 7 0 100 14 7 7 0 000-14M8 12h8M13 9.500l3 2.500-3 2.500',
    <path d="M12 0v5" className="faint" />,
  ),
  ideal_switch: line(
    'M1 12h5.500M8 11.300L17 6.500M17.500 12H23',
    <>
      <path d="M12 0v9" className="faint" />
      <circle cx="7.500" cy="12" r="1.300" />
      <circle cx="16.500" cy="12" r="1.300" />
    </>,
  ),
  ideal_diode: line('M1 12h22M8 7v10l8-5zM16 7v10'),
  ideal_thyristor: line(
    'M1 12h22M8 7v10l8-5zM16 7v10M16 12l3-4.500V5',
    <path d="M12 0v3.500h7V5" className="faint" />,
  ),
  gated_valve: line(
    'M1 12h5V7M6 12v5M8.500 6v12M15.500 6v12M18 12h5M8.500 8h7M8.500 16h7M12 0v4M8.500 4h7M13.500 14l2 2-2 2',
  ),
  // switches that listen to a voltage or a current, on their left
  voltage_controlled_switch: line(
    'M19 1v5.500M19 17.500V23M19 17.500L14 8',
    <>
      <path d="M8 12h7.500" className="faint" strokeDasharray="1.500 1.500" />
      <path d="M1 5h4M3 3v4M1 19h4" />
    </>,
  ),
  current_controlled_switch: line(
    'M19 1v5.500M19 17.500V23M19 17.500L14 8',
    <>
      <path d="M8 12h7.500" className="faint" strokeDasharray="1.500 1.500" />
      <path d="M4 2v20M2 12l2 3 2-3" />
    </>,
  ),
  current_limiter: line(
    'M1 12h3M20 12h3M4 5h16v14H4zM6 16h3l6-8h3',
    <path d="M12 7v10M6.500 12h11" className="faint" />,
  ),
  wired_cable: line(
    'M1 7h4M1 12h4M1 17h4M19 7h4M19 12h4M19 17h4M5 4.500h3v15H5zM16 4.500h3v15h-3z',
    <path d="M8 7h8M8 12h8M8 17h8" className="faint" />,
  ),
  scattering_network: line(
    'M6 4h12v16H6zM1 8h5M1 16h5M18 8h5M18 16h5M14.500 9a2.500 2 0 10-2.500 3 2.500 2 0 11-2.500 3',
  ),
  breaker: line(
    'M1 12h5l11-6M17.500 12H23M16 10.500l3 3M19 10.500l-3 3',
    <path d="M12 0v8.500" className="faint" />,
  ),
  fault: line('M1 12h6M17 12h6M13.500 3L8.500 12.500h7L10.500 21M10 18.500l.5 2.500 2.300-1'),
  open_end: line('M1 12h12M15 8.500l5 7M20 8.500l-5 7'),
  coupled_inductors: line(
    'M7 3v2c5 0 5 3.500 0 3.500 5 0 5 3.500 0 3.500 5 0 5 3.500 0 3.500 5 0 5 3.500 0 3.500V21M17 3v2c-5 0-5 3.500 0 3.500-5 0-5 3.500 0 3.500-5 0-5 3.500 0 3.500-5 0-5 3.500 0 3.500V21',
    <g className="solid">
      <circle cx="4.500" cy="5" r="1" />
      <circle cx="19.500" cy="5" r="1" />
    </g>,
  ),
  ideal_transformer: line(
    'M5 3v2c4.500 0 4.500 3.500 0 3.500 4.500 0 4.500 3.500 0 3.500 4.500 0 4.500 3.500 0 3.500 4.500 0 4.500 3.500 0 3.500V21M19 3v2c-4.500 0-4.500 3.500 0 3.500-4.500 0-4.500 3.500 0 3.500-4.500 0-4.500 3.500 0 3.500-4.500 0-4.500 3.500 0 3.500V21M11 4v16M13 4v16',
  ),
  tap_transformer: line(
    'M6 3v2c4 0 4 3.500 0 3.500 4 0 4 3.500 0 3.500 4 0 4 3.500 0 3.500 4 0 4 3.500 0 3.500V21M18 3v2c-4 0-4 3.500 0 3.500-4 0-4 3.500 0 3.500-4 0-4 3.500 0 3.500-4 0-4 3.500 0 3.500V21M12 4v16M2 18L22 5M19 4.700l3 .3-1.200 2.800',
  ),
  // bridges and converters
  half_bridge: line('M7 2h10M7 22h10M12 2v3M12 5l-4 5M12 10.500v3M12 13.500l-4 5M12 19v3M12 12h10'),
  full_bridge: line(
    'M3 2h18M3 22h18M7 2v3M7 5l-3 5M7 10.500v3M7 13.500l-3 5M7 19v3M17 2v3M17 5l3 5M17 10.500v3M17 13.500l3 5M17 19v3M7 12h3M17 12h-3',
  ),
  asymmetric_bridge: line(
    'M3 2h18M3 22h18M7 2v3M7 5l-3 5M7 10.500V14M4 14h6l-3 0M7 19v3M4.500 19h5L7 14.500zM17 2v3M14.500 9.500h5L17 5zM17 9.500v4M17 13.500l3 5M17 19v3M14.500 5h5',
  ),
  chopper: line(
    'M5 3h14M12 3v3M12 6L8 11M12 11.500v2.500M9 19.500h6L12 14.500zM9 14.500h6M12 19.500V22M5 22h14M12 13h9',
  ),
  dc_converter: line('M3 4h18v16H3zM3 20L21 4M6 7.500h5M6 9.700h5M13.500 16.500h5M13.500 14.300h5'),
  position_switch: line(
    'M1 12h6M8 11.500l8-5M17.500 6H23M17.500 18H23',
    <>
      <circle cx="7.500" cy="12" r="1.300" />
      <circle cx="17" cy="6" r="1.300" />
      <circle cx="17" cy="18" r="1.300" />
    </>,
  ),
  // lines and three phases
  coupled_lines: line(
    'M2 7h4V5h8v4H6V7M14 7h8M2 17h4v-2h8v4H6v-2M14 17h8',
    <path d="M10 10v4M8.800 11.200L10 10l1.200 1.200M8.800 12.800L10 14l1.200-1.200" className="faint" />,
  ),
  phase_splitter: line('M12 12h11M12 12L18 4h5M12 12l6 8h5', <path d="M1 12h11" className="heavy" />),
  three_phase_voltage: line(
    round(12, 12, 9) + 'M6.500 12c1.500-5 4-5 5.500 0s4 5 5.500 0',
    <path d="M7 9c2-3 3 0 5 3s3 6 5 3" className="faint" />,
  ),
  three_phase_current: line(
    round(12, 12, 9) + 'M12 17V7M9.500 9.500L12 7l2.500 2.500',
    <path d="M7.500 15V10M16.500 15V10" className="faint" />,
  ),
  three_phase_meter: line(
    round(12, 12, 8.5) + 'M12 15l4-6',
    <path d="M7 11l1.500.6M12 6.500V8M17 11l-1.500.6" className="faint" />,
  ),
  three_phase_rlc: line(
    'M2 6h3v-1.700h6v3.400H5V6M11 6h2c0-2.700 2.700-2.700 2.700 0 0-2.700 2.700-2.700 2.700 0H20M20 3.500v5M22 3.500v5',
    <path d="M2 12h20M2 18h20" className="faint" />,
  ),
  three_phase_impedance: line(
    'M2 6h4M6 4h12v4H6zM18 6h4M2 12h4M6 10h12v4H6zM18 12h4M2 18h4M6 16h12v4H6zM18 18h4',
  ),
  three_phase_line: line('M2 6h20M2 12h20M2 18h20M7 2.500l-1.500 19M18.500 2.500L17 21.500'),
  three_phase_load: line(
    'M12 1v3M5 4h14M5 4v3M12 4v3M19 4v3M3.200 7h3.600v8H3.200zM10.200 7h3.600v8h-3.600zM17.200 7h3.600v8h-3.600zM5 15v3h14v-3M12 15v3',
  ),
  harmonic_filter: line(
    'M12 1v3M12 4c4 0 4 3.300 0 3.300 4 0 4 3.300 0 3.300 4 0 4 3.300 0 3.300M12 13.900V16M8 16h8M8 18.500h8M12 18.500V21M8.500 21h7',
  ),
  three_phase_transformer: line(
    round(9, 12, 7) + round(15, 12, 7),
    <path
      d="M6 10.500l1.800 2 1.800-2M7.800 12.500V15M15 14.500l1.800-3.500 1.800 3.500z"
      className="faint"
    />,
  ),
  earthing_transformer: line(
    round(12, 9, 7) + 'M9 6l3 3 3-3M12 9v4M12 16v2M8 18h8M9.800 20.200h4.400M11.300 22.300h1.400',
  ),
  three_phase_switch: line(
    'M2 6h6l7-3.500M16 6h6M2 12.500h6l7-3.500M16 12.500h6M2 19h6l7-3.500M16 19h6',
    <path d="M11.500 1v16.500" className="faint" />,
  ),
  three_phase_breaker: line(
    'M2 6h6l7-3.500M17 6h5M2 12.500h6l7-3.500M17 12.500h5M2 19h6l7-3.500M17 19h5M15.500 4.800l2.500 2.500M18 4.800l-2.500 2.500M15.500 11.300l2.500 2.500M18 11.300l-2.500 2.500M15.500 17.800l2.500 2.500M18 17.800l-2.500 2.500',
  ),
  three_phase_fault: line('M3 5h18M3 9h18M3 13h18M14 3l-4.500 9h5L10 21.500M9 19l1 2.500 2.500-1'),
  // controlled sources and gyrator
  voltage_controlled_voltage: controlled('M12 9v3M10.500 10.500h3M10.500 15.500h3', 'V'),
  voltage_controlled_current: controlled('M12 8v8M10 14l2 2.300 2-2.300', 'V'),
  current_controlled_voltage: controlled('M12 9v3M10.500 10.500h3M10.500 15.500h3', 'I'),
  current_controlled_current: controlled('M12 8v8M10 14l2 2.300 2-2.300', 'I'),
  gyrator: line('M2 5h6M2 19h6M8 5a7 7 0 010 14M22 5h-6M22 19h-6M16 5a7 7 0 000 14'),
  polynomial_voltage: controlled('M9.500 15.500c1.500 0 2.500-1 3-3.500s1-3.500 2.500-3.500', 'V'),
  polynomial_current: controlled(
    'M9.500 15.500c1.500 0 2.500-1 3-3.500s1-3.500 2.500-3.500M21 7v10M19.500 15l1.500 2 1.500-2',
    'V',
  ),
  // resistors with a value or a law of their own
  variable_resistor: line('M0 13h4M20 13h4M4 9.500h16v7H4zM6 21L18 4M14.500 4.500L18 4l.500 3.500'),
  potentiometer: line('M0 16h4M20 16h4M4 12.500h16v7H4zM12 2v10M10 9.500l2 2.500 2-2.500'),
  varistor: line('M0 12h4M20 12h4M4 8.500h16v7H4zM3 20h4L18 4h3'),
  curve_resistor: line(
    'M0 12h4M20 12h4M4 7h16v10H4z',
    <path d="M6 15.500c4.500 0 4-3.500 6-3.500s1.500-3.500 6-3.500" className="faint" />,
  ),
  incandescent_lamp: line(
    'M0 12h4M20 12h4M6.300 6.300l11.400 11.400M17.700 6.300L6.300 17.700',
    <circle cx="12" cy="12" r="8" />,
  ),
  exponential_diode: line(
    'M1 15h22M8 10v10l8-5zM16 10v10',
    <path d="M4 7.500h8c2.500 0 3.500-2 4-6" className="faint" />,
  ),
  // bridges for three phases, modules in series, and mean values
  three_phase_bridge: line(
    'M2 2h20M2 22h20' +
      [5, 12, 19].map((x) => `M${x} 2v3l-2.500 4.500M${x} 10v4l-2.500 4.500M${x} 19v3`).join(''),
  ),
  three_level_bridge: line(
    'M3 3h18M3 21h18M8 3v3l-3 4M8 10.500v3l-3 4M8 18v3',
    <>
      <path d="M12 12h9M12 8.500v7" />
      <path d="M8 12h4M14.500 5.500h4M14.500 18.500h4" className="faint" />
    </>,
  ),
  vienna_rectifier: line(
    'M2 3h20M2 21h20M12 3v2.500M9 9.500h6L12 5.500zM9 5.500h6M12 9.500v5M9 18.500h6l-3-4zM9 14.500h6M12 18.500V21M2 12h10M12 12h3l4-2.500M19.500 12H22',
  ),
  diode_rectifier: line(
    'M3 3h18M3 21h18M12 3v2.500M9 9.500h6L12 5.500zM9 5.500h6M12 9.500v5M9 18.500h6l-3-4zM9 14.500h6M12 18.500V21M2 12h10',
  ),
  thyristor_bridge: line(
    'M3 3h18M3 21h18M12 3v2.500M9 9.500h6L12 5.500zM9 5.500h6M12 9.500v5M9 18.500h6l-3-4zM9 14.500h6M12 18.500V21M2 12h10M12 5.500l4.500 2.500H19M12 14.500l4.500 2.500H19',
  ),
  modules: line('M7 2h10v5H7zM7 9.500h10v5H7zM7 17h10v5H7zM12 0v2M12 7v2.500M12 14.500V17M12 22v2'),
  modular_arm: line(
    'M12 0v2M7 2h10v5H7zM12 7v2M7 14h10v5H7zM12 19c-2.500 0-2.500 2.300 0 2.300V24',
    <path d="M12 9.500v4" strokeDasharray="1.200 1.200" className="faint" />,
  ),
  modular_leg: line('M4 1h16M4 23h16M12 1v2M8 3h8v5H8zM12 8v8M8 16h8v5H8zM12 21v2M12 12h10'),
  modular_converter: line(
    'M2 1.500h20M2 22.500h20' +
      [5, 12, 19]
        .map(
          (x) =>
            `M${x} 1.500V4M${x - 2.5} 4h5v4.500h-5zM${x} 8.500v7M${x - 2.5} 15.500h5V20h-5zM${x} 20v2.500`,
        )
        .join(''),
  ),
  average_dc_converter: mean('M6 8h5M6 10.200h5M13.500 16.500h5M13.500 14.300h5'),
  average_bridge: mean('M6 8h5M6 10.200h5M12.800 15.500c1-3 2-3 3 0s2 3 3 0'),
  average_rectifier: mean('M5 9.200c1-3 2-3 3 0s2 3 3 0M13.500 16.500h5M13.500 14.300h5'),
  // controllers of converters
  dc_converter_controller: line(
    'M2 7h20v10H2zM8 7V4M16 7V4M5 14v-4h3v4h3v-4h1.500v4h3',
    <path d="M17 12h3.500" className="faint" />,
  ),
  rectifier_controller: line(
    'M2 13c2-9 5-9 7 0M9 13c2-9 5-9 7 0M16 13c1.500-7 4-9 6-4',
    <path d="M4.500 17v4M11.500 17v4M18.500 17v4M2 21h20" />,
  ),
  cycloconverter_controller: line(
    'M1.500 12C4 4 9 4 12 12s8 8 10.500 0',
    <path
      d="M1.500 12l1.500-5 1 3 1.500-6 1 4 1.500-3 1.200 4 1.300-1.500 1.500 6 1.500 2 1-1 1.500 5 1-3 1.500 4 1-5 1.500 2.500 1.500-5"
      className="faint"
    />,
  ),
  thyristor_voltage_controller: line(
    'M2 12h3V5.500c2 .5 3.500 3 4.500 6.500h5v6.500c2-.5 3.500-3 4.500-6.500h3',
    <path d="M2 12c2.500-9 5-9 7.500 0s7 9 9.500 0" className="faint" />,
  ),
  // position of a rotor
  encoder: line(
    round(8, 12, 6.5) + round(8, 12, 1.2) + 'M16 10V6h3v4h3V6M16 18v-4h1.500v4h3v-4H22',
    <path
      d="M8 5.500V8M8 16v2.500M1.500 12H4M12 12h2.500M3.400 7.400l1.800 1.800M10.800 14.800l1.800 1.800M3.400 16.600l1.800-1.800M10.800 9.200l1.800-1.800"
      className="faint"
    />,
  ),
  decoder: line(
    'M2 9V5h3v4h3V5M2 19v-4h1.500v4h3v-4H8M11 12h3M12.500 10.500L14 12l-1.500 1.500M17 18V6M17 18h6M17 18l5-8',
  ),
  hall_sensors: machine(
    <>
      <path
        d="M22 11.500h4v4h-4zM11.200 29.500l3.500-2 2 3.500-3.500 2zM36.800 29.500l-3.500-2-2 3.500 3.500 2z"
        className="heavy"
      />
      <path d="M20 28v-8l8 8v-8" />
    </>,
  ),
  position_sensor: line(
    round(12, 12, 9.5) + 'M12 12l6-5',
    <>
      <path d="M12 2.500v2.500M12 19v2.500M2.500 12H5M19 12h2.500" className="faint" />
      <circle cx="12" cy="12" r="1.500" className="solid" />
    </>,
  ),
  resolver: line(
    round(12, 12, 10.5) + 'M9 12c0-2 2-2 2 0 0-2 2-2 2 0 0-2 2-2 2 0',
    <path
      d="M12 4.500c-1.800 0-1.800 1.500 0 1.500-1.800 0-1.800 1.500 0 1.500M16 17c0 1.800 1.500 1.800 1.500 0"
      className="faint"
    />,
  ),
  resolver_converter: line(
    'M2 9c1.500-6 3-6 4.500 0S9.500 15 11 9M2 18c1.500-5 4-5 9 0M13 13h3M14.500 11.500L16 13l-1.500 1.500M18 18V7M18 18h5M18 18l4.500-7',
  ),
  power_sensor: line(
    round(12, 12, 8.5) + 'M1 12h2.500M20.500 12H23M12 20.500V23M7.500 9l2 6 2.500-6 2.500 6 2-6',
  ),
  // a relay with its coil and contacts
  relay: line(
    'M3 6h6v12H3zM3 15l6-6M6 2v4M6 18v4M13 19h2l6-8M13 5h3',
    <path d="M9 12h7.500" className="faint" />,
  ),
  // heat
  heat_capacity: line(
    'M4 7h16v13H4zM8 17c-2-2 2-3 0-5.500M12 17c-2-2 2-3 0-5.500M16 17c-2-2 2-3 0-5.500',
    <path d="M12 7V2" />,
  ),
  heat_resistance: line(
    'M1 12h3M20 12h3M4 5h16v14H4z',
    <path d="M7 5v14M10 5v14M13 5v14M16 5v14" className="faint" />,
  ),
  cauer_ladder: line(
    'M1 6h3M4 4h5v4H4zM9 6h5M14 4h5v4h-5zM19 6h4M11.500 6v7M8.500 13h6M8.500 15.500h6M11.500 15.500V21M21 6v7M18.500 13h5M18.500 15.500h5M21 15.500V21M9 21h14',
  ),
  foster_ladder: line(
    'M1 9h2M3 7h6v4H3zM9 9h6M15 7h6v4h-6zM21 9h2M2 9v8h3M7 17h3V9M5 14.500v5M7 14.500v5M14 9v8h3M19 17h3V9M17 14.500v5M19 14.500v5',
  ),
  heat_sink: line(
    'M3 20h18M3 16h18v4H3zM5 16V6M9 16V6M12 16V6M15 16V6M19 16V6',
    <path d="M7 4c-1-1 1-1.500 0-3M12 4c-1-1 1-1.500 0-3M17 4c-1-1 1-1.500 0-3" className="faint" />,
  ),
  heating_resistor: line(
    'M1 16h4M5 13h14v6H5zM19 16h4M8 10.500c-1.500-1.500 1.500-3 0-5M12 10.500c-1.500-1.500 1.500-3 0-5M16 10.500c-1.500-1.500 1.500-3 0-5',
  ),
  heat_source: line(
    round(12, 12, 8.5) +
      'M12 16.500c-3 0-4-2.500-2.500-4.500.8 1 1.500.8 1.500 0 0-1.500 0-3 1.500-4.500.3 2.500 3 3.500 3 6 0 1.800-1.500 3-3.500 3',
  ),
  temperature_source: line(
    'M10 14V4.500a2 2 0 014 0V14a4 4 0 11-4 0z',
    <path d="M12 17V9M16.500 6H19M16.500 9H19M16.500 12H19" className="faint" />,
  ),
  heat_meter: line(
    round(12, 12, 8.5) + 'M10.500 13V8a1.500 1.500 0 013 0v5a2.500 2.500 0 11-3 0M1 12h2.500M20.500 12H23',
  ),
  // turning and moving in a line
  inertia: line('M1 12h6M7 4h10v16H7zM17 12h6', <path d="M10 4v16M14 4v16" className="faint" />),
  torsion_spring: line('M1 12h4M19 12h4M5 5v14M19 5v14M5 12l2-4 2.500 8 2.500-8 2.500 8 2.500-8 2 4'),
  rotary_friction: line(
    'M1 10h22M1 14h22M6 7.500h12M6 16.500h12',
    <path
      d="M7 7.500L9 5M11 7.500L13 5M15 7.500L17 5M7 19l2-2.500M11 19l2-2.500M15 19l2-2.500"
      className="faint"
    />,
  ),
  clutch: line('M1 12h8M9 4v16M13 4v16M13 12h10M17 5l-3 2M17 5v3M17 19l-3-2M17 19v-3'),
  rack_drive: line(
    round(12, 8, 5.5) +
      round(12, 8, 1) +
      'M2 21h20M2 17h2l1.200-2h2l1.300 2h2l1.200-2h1.600l1.200 2h2l1.300-2h2l1.200 2h1',
  ),
  torque_source: line(
    'M12 12h.1M5 16a8 8 0 1114 0M19 16l-3.500-.8M19 16l1-3.500',
    <path d="M1 12h2" className="faint" />,
  ),
  speed_source: line(
    round(12, 12, 8.5) +
      'M8 9.500c-1.500 3-.5 5.500 1.500 5.500 1.500 0 2.500-1.500 2.500-3 0 1.500 1 3 2.500 3 2 0 3-2.500 1.500-5.500M1 12h2.500M20.500 12H23',
  ),
  rotation_meter: line(
    'M3.500 15a8.500 8.500 0 0117 0M12 15l4-5.500M1 19h22',
    <path d="M12 6.500V8M6 9l1.200 1M18 9l-1.200 1" className="faint" />,
  ),
  mass: line('M4 5h16v12H4zM2 20h20M20 11h3', <path d="M7 17v3M17 17v3" className="faint" />),
  linear_spring: line('M1 12h3l1.500-5 3 10 3-10 3 10 3-10 1.500 5h4'),
  linear_friction: line(
    'M5 6h14v8H5zM1 10h4M19 10h4M2 16.500h20',
    <path d="M4 16.500L2 20M9 16.500L7 20M14 16.500L12 20M19 16.500L17 20" className="faint" />,
  ),
  linear_stop: line(
    'M1 12h8M9 7v10M15 4v16',
    <path d="M15 6l4-2M15 10l4-2M15 14l4-2M15 18l4-2" className="faint" />,
  ),
  force_source: line('M2 12h13M11 7.500l5 4.500-5 4.500M19 4v16'),
  velocity_source: line(round(12, 12, 8.5) + 'M8 8.500l4 7.500 4-7.500M1 12h2.500M20.500 12H23'),
  motion_meter: line('M2 8h20v8H2zM6 8v4M10 8v3M14 8v4M18 8v3M12 21v-3M10.500 19.500L12 18l1.500 1.500'),
  // electronics
  operational_amplifier: line(
    'M6 3l14 9-14 9zM1 8h5M1 16h5M20 12h3',
    <path d="M8 8.500h3M9.500 7v3M8 15.500h3" className="faint" />,
  ),
  transconductance_amplifier: line(
    'M6 2l12 6v8L6 22zM1 8h5M1 16h5M18 12h5',
    <path d="M8.500 12h7M13 9.500l2.500 2.500-2.500 2.500" className="faint" />,
  ),
  push_pull_output: line(
    'M9 3.500v7M9 13.500v7M9 6.200l6-3.200V0M9 7.800l6 3.200v2l-6 3.200M9 17.800l6 3.200v3M15 12h8M1 12h4M5 7v10M5 7h4M5 17h4',
  ),
  comparator: line('M6 3l14 9-14 9zM1 8h5M1 16h5M20 12h3', <path d="M8 14.500h3v-5h3" className="faint" />),
  logic_gate: line(
    'M5 4h6a8 8 0 010 16H5zM1 8.500h4M1 15.500h4' + round(20.8, 12, 1.6),
    <path d="M8 14.500h2.500v-5H13" className="faint" />,
  ),
  logic_memory: line(
    'M6 3h12v18H6zM2 7.500h4M2 16.500h4M18 7.500h4M18 16.500h4M6 14.300l3.500 2.200L6 18.700',
    <path d="M9.500 5.500v4h1.200a2 2 0 000-4z" className="faint" />,
  ),
  supply_rail: line('M12 22V9M5 9h14', <path d="M12 2v4.500M9.700 4.250h4.600" className="faint" />),
  busbar: line('M6 12v7M12 12v7M18 12v7M12 4v8', <path d="M2.500 12h19" className="heavy" />),
  timer: line(
    'M5 3h14v18H5zM1 8h4M1 16h4M19 12h4',
    <path d={round(12, 12, 4.5) + 'M12 9.200V12l2 1.300'} className="faint" />,
  ),
  voltage_controlled_oscillator: line(
    round(12, 12, 8.5) + 'M7 12c1.700-5 3.300-5 5 0s3.300 5 5 0M1 12h2.500M20.500 12H23',
    <path d="M3.500 22L20.500 2.500M16.500 2.700l4-.200-.100 4" className="faint" />,
  ),
  crystal: line('M1 12h6M17 12h6M7 6v12M17 6v12M10 5h4v14h-4z'),
  analog_multiplier: line('M5 3h8l6 9-6 9H5zM1 8h4M1 16h4M19 12h4M8 9l6 6M14 9l-6 6'),
  gate_thyristor: line('M1 12h22M8 7v10l8-5zM16 7v10M16 14.500l3 3V22'),
  light_emitting_diode: line(
    'M1 14h22M8 9v10l8-5zM16 9v10',
    <path d="M11 6l3.500-3.500M12 2.500h2.500V5M16 7l3.500-3.500M17 3.500h2.500V6" className="faint" />,
  ),
  photodiode: line(
    'M1 14h22M8 9v10l8-5zM16 9v10',
    <path d="M14.500 2.500L11 6M11 3.500V6h2.500M19.500 3.500L16 7M16 4.500V7h2.500" className="faint" />,
  ),
  optocoupler: line(
    'M3 3h18v18H3zM0 7h7v3.500M0 17h7v-3.500M4.800 10.500h4.400L7 13.500zM4.800 13.500h4.400M15 8.500v7M15 10.500l3-3.500h6M15 13.500l3 3.500h6',
    <path d="M10.500 10.800H13M12 9.800l1 1-1 1M10.500 13.500H13M12 12.500l1 1-1 1" className="faint" />,
  ),
  // conductors and transformers of any number
  coupled_windings: line(
    [3.5, 10.5, 17.5].map((x) => `M${x} 3v1.500${'c4.200 0 4.200 3.750 0 3.750 '.repeat(4)}V21`).join(''),
    <g className="solid">
      {[1.8, 8.8, 15.8].map((x) => (
        <circle key={x} cx={x} cy="4.500" r="0.900" />
      ))}
    </g>,
  ),
  multiconductor_line: line('M2 4.500h20M2 9.500h20M2 14.500h20M2 19.500h20M7 2L5.500 22M18.500 2L17 22'),
  three_winding_transformer: line(round(8.2, 8.5, 6) + round(15.8, 8.5, 6) + round(12, 15.3, 6)),
  phase_shifting_transformer: line(
    round(9, 12, 7) + round(15, 12, 7),
    <path d="M3 21.500L20.500 3M16.500 3h4v4" className="faint" />,
  ),
  three_phase_variable_load: line(
    'M12 1v3M5 4h14M5 4v3M12 4v3M19 4v3M3.200 7h3.600v8H3.200zM10.200 7h3.600v8h-3.600zM17.200 7h3.600v8h-3.600zM5 15v3h14v-3M12 15v3',
    <path d="M2 21.500L22 6M18.300 6H22v3.700" className="faint" />,
  ),
  // measurements and controllers for grids
  phasor_measurement: line(
    round(12, 12, 9) + 'M12 12l6-4.500M14.500 7.300l3.500.2-.8 3.400',
    <path d="M12 3v18M3 12h18" className="faint" />,
  ),
  impedance_scan: line('M4.500 17c4 0 5-1.500 7-11 2 9.500 3 11 9 11', axes),
  solar_plant_controller: small('MPP'),
  wind_turbine: line(
    'M12 9.500V1.500M12 9.500l7 4M12 9.500l-7 4',
    <>
      <path d="M11.500 11.500L10.500 23h3l-1-11.500" className="faint" />
      <circle cx="12" cy="9.500" r="1.300" className="solid" />
    </>,
  ),
  pitch_controller: line(
    'M5 19C6 12 12 6 19 5c-1 7-7 13-14 14z',
    <path d="M14.500 20.500a10 10 0 006-6M18.300 15.700l2.200-1.200 1.200 2.200" className="faint" />,
  ),
  power_tracker: line(
    'M4 20C9 18 11 6 14.500 6c3 0 3.500 8 4.500 14',
    <>
      {axes}
      <circle cx="14.500" cy="6" r="1.500" className="solid" />
      <path d="M8 9l2.500-3M10.500 9V6H7.500" className="faint" />
    </>,
  ),
  islanding_detection: line(
    'M2 7v10M2 12h4M6 12l5-4.500M11 12h1.500M22.500 12a5 5 0 11-10 0 5 5 0 0110 0z',
    <path d="M15 12c.800-2.500 1.700-2.500 2.500 0s1.700 2.500 2.500 0" className="faint" />,
  ),
  grid_forming_controller: line(
    'M6 5l13 6',
    <>
      {axes}
      <path d="M7 16c1-3 2-3 3 0s2 3 3 0 2-3 3 0 2 3 3 0" />
    </>,
  ),
  // machines
  single_phase_induction: machine(
    <>
      <path d={round(24, 24, 9.5)} />
      <path d="M18 24c2-5 4-5 6 0s4 5 6 0" />
    </>,
  ),
  switched_reluctance: machine(<path d="M20.500 14.500h7v6h6v7h-6v6h-7v-6h-6v-7h6z" />),
  stepper: machine(
    <>
      <path d={round(24, 24, 6)} />
      <path d={spokes(10, 6, 10)} />
    </>,
  ),
  stepper_driver: line('M3 20h4v-4h4v-4h4V8h4V4h2', <path d="M3 13h3V9.500h3V6h3V3" className="faint" />),
  reluctance_commutation: line('M2 7h2V3h5.500v4H22M2 14h7v-4h5.500v4H22M2 21h12v-4h5.500v4H22'),
  // magnetic circuits
  winding: line(
    'M1 4h7l8 3.500M8 8.500l8 3.500M8 13l8 3.500M8 17.500l8 3.500M1 20h5',
    <path d="M9 1v22M15 1v22" className="faint" />,
  ),
  magnetic_path: line('M21 9V3H3v18h18v-6h-5v1H8V8h8v1z', <path d="M18.500 9v6" className="faint" />),
  permanent_magnet: line(
    'M2 7h20v10H2zM12 7v10',
    <path
      d="M5.500 14.500v-5l3 5v-5M18.500 10c-3-1.500-3.500 1.700-1.500 2s1.500 3.500-1.500 2"
      className="faint"
    />,
  ),
  eddy_currents: line(
    'M3 3h18v18H3z',
    <path d="M17 12a5 5 0 11-1.500-3.500M15.800 5.500v3h-3" className="faint" />,
  ),
  magnetic_ground: line('M8 2v4a4 4 0 008 0V2M12 10v4M5 14h14M8 17.500h8M10.800 21h2.400'),
  mmf_source: line(round(12, 12, 8.5) + 'M9.800 16.500V7.500h5M9.800 12h4M1 12h2.500M20.500 12H23'),
  flux_source: line(round(12, 12, 8.5) + round(12, 12, 3) + 'M12 6.500v11M1 12h2.500M20.500 12H23'),
  magnetic_meter: line(
    round(12, 12, 8.5) + 'M9 8v4a3 3 0 006 0V8M1 12h2.500M20.500 12H23',
    <path d="M9 9.500h1.500M13.500 9.500H15" className="faint" />,
  ),
  // sensors
  thermocouple: line(
    'M22 5h-7L6 12l9 7h7',
    <g className="solid">
      <circle cx="6" cy="12" r="2.200" />
    </g>,
  ),
  peltier_element: line(
    'M3 3.500h18v3H3zM3 17.500h18v3H3zM6 6.500v11M9.500 6.500v11M14.500 6.500v11M18 6.500v11',
    <path d="M12 15.500v-7M10.500 10l1.500-1.500 1.500 1.500" className="faint" />,
  ),
  accelerometer: line(
    'M2 4h20v16H2zM9 8.500h6v7H9zM2 12h1.500l1-2.500 2 5 1-2.500H9M15 12h1.500l1-2.500 2 5 1-2.500H22',
  ),
  rate_gyro: line(
    round(12, 11, 5.5) + 'M12 1.500v19',
    <path d="M4 15.500c1.500 4.500 14.500 4.500 16 0M20 15.500l1 3M20 15.500l-3 .600" className="faint" />,
  ),
  proximity_sensor: line(
    'M2 7h8v10H2zM21 4v16',
    <path d="M12.500 9.500c1.200 1.600 1.200 3.400 0 5M15.500 7.500c2.200 3 2.200 6 0 9" className="faint" />,
  ),
  strain_bridge: line(
    'M12 2l10 10-10 10L2 12z',
    <path d="M7 12h10M15 10l2 2-2 2M9 10l-2 2 2 2" className="faint" />,
  ),
  pressure_transducer: line(
    'M3 21V10h18v11M3 10c5 5.500 13 5.500 18 0',
    <path
      d="M7 2v5.500M5.700 6.200L7 7.500l1.300-1.300M12 2v8M10.700 8.700L12 10l1.300-1.300M17 2v5.500M15.700 6.200L17 7.500l1.300-1.300"
      className="faint"
    />,
  ),
  magnet_rotor: line(
    round(12, 12, 10) + round(12, 12, 7.5) + 'M12 4.500v15',
    <path
      d="M7.500 14v-4l2.200 4v-4M16.500 10.200c-2.200-.800-2.800 1.300-1.200 1.700s1.200 2.700-1.200 1.900"
      className="faint"
    />,
  ),
  // actuators
  solenoid: line(
    'M3 4h12v4H3zM3 16h12v4H3zM7 10.500h15v3H7z',
    <path d="M4 8l3-4M7.500 8l3-4M11 8l3-4M4 20l3-4M7.500 20l3-4M11 20l3-4" className="faint" />,
  ),
  piezo_stack: line(
    'M6 4h12v16H6zM6 7.200h12M6 10.400h12M6 13.600h12M6 16.800h12M12 4V1M12 20v3',
    <path d="M2.500 5.600H6M18 8.800h3.500M2.500 12H6M18 15.200h3.500M2.500 18.400H6" className="faint" />,
  ),
  piezo_bender: line(
    'M3 3v12M3 7.500c8 0 14 3 18 9M3 11c7 0 12 2.500 15.800 8M21 16.500L18.800 19',
    <path d="M6 5h15M18.500 8v4M17 10.500l1.500 1.500 1.500-1.500" className="faint" />,
  ),
  piezo_rotor: line(
    'M5 17h14v4H5zM12 17v-6M3 13.500l18-5',
    <path d="M20.500 13a9 9 0 00.500-8M18.900 6.400L21 5l1.500 2" className="faint" />,
  ),
  rotary_actuator: line(
    round(12, 17, 3.5) + 'M12 13.500V4',
    <path
      d="M4 10a10 10 0 0116 0M3.700 6.800L4 10l3.200-.300M20.300 6.800L20 10l-3.200-.300"
      className="faint"
    />,
  ),
  linear_actuator: line(
    'M2 9h12v10H2zM14 12.500h8v3h-8z',
    <path d="M12 4h10M20 2l2 2-2 2M14 2l-2 2 2 2" className="faint" />,
  ),
  linear_motor: line(
    'M2 17h20v4H2zM7 17v4M12 17v4M17 17v4M5 7h14v7.500H5z',
    <path d="M8.500 14.500V11M12 14.500V11M15.500 14.500V11M7 3.500h10M15 1.500l2 2-2 2" className="faint" />,
  ),
  // what stands still
  housing: line(
    round(12, 14, 2.5) + 'M2 20h20M5.500 20v-6a6.500 6.500 0 0113 0v6',
    <path d="M6 20l-2 3M11 20l-2 3M16 20l-2 3M21 20l-2 3" className="faint" />,
  ),
  frame: line('M10 2v20M10 12h13', <path d="M10 4L6 7M10 9l-4 3M10 14l-4 3M10 19l-4 3" className="faint" />),
  // waves of sources
  source_wave: line('M4 15c1.200-9 3-9 4.200 0H11V7h3.500v8H17l4-8', axes),
  wave_voltage_source: line(
    round(12, 12, 8.5) + 'M7 14.500h2.500v-5h5v5H17M1 12h2.500M20.500 12H23',
    <path d="M1 5.500h3.500M2.750 3.750v3.500" className="faint" />,
  ),
  wave_current_source: line(
    round(12, 12, 8.5) + 'M7 14.500h2.500v-5h5v5H17M1 12h2.500M20.500 12H23',
    <path d="M8 1.500h7.500M13.800 .100l1.700 1.400-1.700 1.400" className="faint" />,
  ),
  // a circuit as one block
  circuit: line(
    'M5 8V5h4l1-2 2 4 2-4 1 2h4v14H5v-3M5 8a4 4 0 100 8 4 4 0 000-8',
    <circle cx="19" cy="12" r="1.500" className="solid" />,
  ),
}
