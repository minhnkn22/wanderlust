// The equipment ledger belongs to the traveller, independent of the tile.
export function buyKit(pack, row) {
  if (
    !row ||
    !Number.isSafeInteger(row.price) ||
    row.price <= 0 ||
    !(pack.cash >= row.price) ||
    pack.gear?.[row.id]
  )
    return false
  pack.cash -= row.price
  pack.gear ??= {}
  pack.gear[row.id] = true
  return true
}
export function fitted(pack, shop, key) {
  return (
    shop.stock.find((q) => q.effect === key && pack.gear?.[q.id])?.value ?? 1
  )
}
