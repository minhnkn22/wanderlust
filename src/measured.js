// The measured figure is the CC0 hm08 body at its own proportions.
// `?body=legacy` keeps the earlier rig available for comparison captures.
export const measured =
  typeof location === 'undefined' ||
  new URLSearchParams(location.search).get('body') !== 'legacy'
