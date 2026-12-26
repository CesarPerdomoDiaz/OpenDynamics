import { createRoot } from 'react-dom/client'
import '@fontsource-variable/ibm-plex-sans'
import '@fontsource/ibm-plex-mono/400.css'
import '@xyflow/react/dist/style.css'
import 'uplot/dist/uPlot.min.css'
import './app.css'
import { App } from './App'
import { useStore } from './store'

// Read-only handle for the automated editor tests and for debugging from the console.
;(window as unknown as { studio: unknown }).studio = { state: () => useStore.getState() }
createRoot(document.getElementById('root')!).render(<App />)
