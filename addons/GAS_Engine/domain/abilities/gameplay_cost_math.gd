## Cost arithmetic, including validation of fractions and finite resolved amounts.
## @meta_addon: GAS_Engine
## @meta_license: GAS_Engine Community Use License 1.0
class_name GameplayCostMath extends RefCounted


enum Status { OK, PERCENT_OUT_OF_RANGE, NON_FINITE_VALUE }


class Quote extends RefCounted:
	var status: GameplayCostMath.Status = GameplayCostMath.Status.OK
	var amount: float = 0.0


static func price(authored: float, reference_value: float, fractional: bool) -> Quote:
	var quote: Quote = Quote.new()
	var amount: float = authored
	if fractional:
		if not is_finite(authored) or authored < 0.0 or authored > 1.0:
			quote.status = Status.PERCENT_OUT_OF_RANGE
			return quote
		amount *= reference_value
	if not is_finite(amount):
		quote.status = Status.NON_FINITE_VALUE
		return quote
	quote.amount = maxf(amount, 0.0)
	return quote
