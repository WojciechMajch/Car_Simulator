class_name PlayerWallet
extends RefCounted
## One player's money. Owned by PlayerEquipment next to the inventory.
##
## The balance only changes through `add` and `try_spend`, so every transaction
## either goes through completely or leaves the balance untouched. A network
## layer replicates `balance` and runs these on the authority.

signal changed(balance: int)

const STARTING_BALANCE: int = 1500

var balance: int = 0:
	set(value):
		balance = maxi(value, 0)
		changed.emit(balance)


func _init(starting: int = STARTING_BALANCE) -> void:
	balance = starting


func can_afford(amount: int) -> bool:
	return amount >= 0 and amount <= balance


## Adds a non-negative amount. Returns false for a negative one.
func add(amount: int) -> bool:
	if amount < 0:
		return false
	if amount > 0:
		balance += amount
	return true


## Takes `amount` if the balance covers it. Returns false and changes nothing
## otherwise.
func try_spend(amount: int) -> bool:
	if not can_afford(amount):
		return false
	if amount > 0:
		balance -= amount
	return true


static func format(amount: int) -> String:
	var digits: String = str(absi(amount))
	var grouped: String = ""
	while digits.length() > 3:
		grouped = "," + digits.right(3) + grouped
		digits = digits.left(digits.length() - 3)
	return ("-$" if amount < 0 else "$") + digits + grouped
