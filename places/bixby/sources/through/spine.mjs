// Read the same mapped alignment and repaired deck as the original California drive.
// Keep the historic station for looking up imagery, shelves and towns only. The Atum
// profile will measure its own distance on the ellipsoid after rounding bends.
import { along, length } from '../../../../src/drivePath.js'
import { alignDeck } from '../../../../src/alignment.js'
import { roadBed } from '../../../../src/roadSurvey.js'
import coastal from '../../../../src/data/coastal.json' with { type: 'json' }
import refined from '../../../../src/data/refined.json' with { type: 'json' }

const height = roadBed(alignDeck(coastal, refined), [], () => false)
const samples = []
for (let station = 0; station <= length; station += 4) {
  const { x, z } = along(station)
  samples.push([station, x, z, height(station)])
}
process.stdout.write(JSON.stringify(samples))
