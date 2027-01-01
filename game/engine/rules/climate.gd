class_name Climate extends RefCounted
## Time of day and air temperature.

const DAY_SECONDS := 1200.0 ## a full day and night
const MORNING := 6.5 ## when you wake up after sleeping

## Degrees Celsius: 27 in the afternoon, 5 in the small hours, colder up the mountain.
static func air(clock: float, height: float) -> float:
	return 16.0 + 11.0 * cos((clock - 14.0) / 24.0 * TAU) - maxf(height - 10.0, 0.0) * 0.12

static func night(clock: float) -> bool:
	return clock < 5.5 or clock >= 19.5

## Real seconds from now until morning.
static func until_morning(clock: float) -> float:
	return fposmod(MORNING - clock, 24.0) / 24.0 * DAY_SECONDS
