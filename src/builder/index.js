import { compile } from './compile'
import { length } from '../coast'
const lanes = import.meta.glob('./lanes/*.json', {
  eager: true,
  import: 'default',
})
const specs = import.meta.glob('./districts/*.json', {
  eager: true,
  import: 'default',
})
const regions = import.meta.glob('./regions/*.json', {
  eager: true,
  import: 'default',
})
const maps = import.meta.glob(
  ['../data/*.json', '!../data/{pch,sectorKeys,road,streets,stride}.json'],
  { eager: true, import: 'default' },
)
export const districts = new Map()
export const geography = {}
for (const [path, spec] of Object.entries(specs)) {
  if (path !== './districts/' + spec.id + '.json')
    throw Error('Mismatched district filename ' + path)
  const map = maps['../data/' + spec.id + '.json']
  const district = compile(
    spec,
    regions['./regions/' + spec.region + '.json'],
    map,
    length,
  )
  if (spec.avenues) {
    district.lanes = lanes['./lanes/' + spec.id + '.json']
    if (district.lanes?.length !== spec.avenues.routes.length * 2)
      throw Error('Rebuild traffic lanes for ' + spec.id)
  }
  districts.set(spec.id, district)
  geography[spec.id] = map
}
