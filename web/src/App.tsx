import { BrowserRouter, Routes, Route } from 'react-router-dom'
import NavBar from './components/NavBar'
import Home from './pages/Home'
import About from './pages/About'
import KerrBlackHole from './exhibits/KerrBlackHole'
import Schwarzschild from './exhibits/Schwarzschild'

export default function App() {
  return (
    <BrowserRouter>
      <NavBar />
      <Routes>
        <Route path="/" element={<Home />} />
        <Route path="/about" element={<About />} />
        <Route path="/exhibit/kerr" element={<KerrBlackHole />} />
        <Route path="/exhibit/schwarzschild" element={<Schwarzschild />} />
      </Routes>
    </BrowserRouter>
  )
}
