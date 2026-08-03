import express from 'express'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const distDir = path.resolve(__dirname, '..', 'dist')
const port = process.env.PORT ? Number(process.env.PORT) : 8080

const app = express()
app.use(express.static(distDir, { maxAge: '1h', extensions: ['html'] }))
app.get('*', (_req, res) => {
  res.sendFile(path.join(distDir, 'index.html'))
})
app.listen(port, () => {
  console.log(`bumpy listening on :${port}`)
})
