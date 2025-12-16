import { useState } from 'react'
import SubmitProof from './SubmitProof'
import './App.css'

function App() {
  return (
    <><SubmitProof oracleAddress={import.meta.env.VITE_ORACLE_ADDRESS} /></>
  )
}

export default App
