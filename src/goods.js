export const goods = {
  food: ['Sea salt chips', 225, 'Eating chips', 2.9],
  water: ['Spring water', 175, 'Drinking water', 2.45],
  meal: ['Fresh meal', 875, 'Eating lunch', 4.35],
  coffee: ['Cold brew', 350, 'Sipping coffee', 2.9],
}
export const orderLabel = (k) => goods[k][0] + ' · ' + money(goods[k][1])
export const money = (cents) => '$' + (cents / 100).toFixed(2)
