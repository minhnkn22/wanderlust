import source from './assets/leafClimate.bin?inline&url'
import meta from './data/coastal.json'
import { unpack } from './meshkit'
import { canopyClimate } from './cropRows'

export const leafTint = canopyClimate(meta, unpack(source))
