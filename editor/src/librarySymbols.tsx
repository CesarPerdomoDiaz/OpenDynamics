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
  battery: line('M2 12h7M9 5v14M13 8.500v7M13 12h9M16 4.500h4M18 2.500v4'),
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
  // a circuit as one block
  circuit: line(
    'M5 8V5h4l1-2 2 4 2-4 1 2h4v14H5v-3M5 8a4 4 0 100 8 4 4 0 000-8',
    <circle cx="19" cy="12" r="1.500" className="solid" />,
  ),
}
