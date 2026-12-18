# Changelog

## 7.6.1 - 2026-12-17

- Fix the `Hammer.ETS.FixWindow.set/4` typespec rejecting a count of 0. The spec said `pos_integer()`, so Dialyzer flagged callers that reset a counter with `set(key, scale, 0)`, although the function has always accepted it. The spec is now `non_neg_integer()`. No runtime change. (#228)
- Docs: the tutorial and the v7 upgrade guide now suggest `{:hammer, "~> 7.0"}` instead of `"~> 7.0.0"`, which held anyone who copied it on 7.0.x and away from every later fix. The README already had it right.

## 7.6.0 - 2026-11-20

- Fix `LeakyBucket` (ETS and Atomic backends) and `TokenBucket` (Atomic backend) returning a flat `{:deny, 1000}`; they now return the real time in milliseconds until the hit would be allowed, as the ETS `TokenBucket` has since 7.5.0. The leaky buckets count in whole seconds, so their value runs to the second boundary at which the bucket has leaked enough. **Behaviour change:** the value is no longer always 1000. It can be much larger (e.g. up to 144000 for a bucket 144 over capacity at `leak_rate: 1`) or smaller (down to 1 when the next second is about to start). Code that converts it to a `retry-after` header should round up and floor at 1 second. A rate of 0 still answers `{:deny, 1000}`. (#221)
- Fix `LeakyBucket` (ETS and Atomic backends) allowing a hit whenever the level was below capacity, whatever its cost, so a bucket could be filled to `capacity - 1 + cost`. A hit is now allowed only if the level after it stays within capacity, as the moduledoc always said and as the Mnesia backend does. **Behaviour change:** hits with `cost > 1` that used to overfill the bucket are now denied; hits with `cost: 1` behave as before. A `cost` larger than `capacity` is never allowed. (#222)
- `use Hammer, backend: :atomic, algorithm: :sliding_window` now raises an `ArgumentError` saying that sliding window is not available for the Atomic backend and pointing to the ETS backend. It already failed at compile time, but with an unhelpful "could not load module" error. The error for an unknown Atomic algorithm now says "algorithm" rather than "backend" and no longer lists `:sliding_window`. (#222)
- Fix Atomic `FixWindowPerKey` hanging on a key forever. Resetting an expired window took a lock in the key's atomic; a process killed while holding it (for example a request process shut down mid-call) left the lock behind, and every later `hit` or `inc` on that key spun on it without returning. An expired window is now replaced by a fresh atomic, so there is no lock. A lock left behind by 7.5.1 or earlier is treated as an expired window. (#222)
- Fix `TokenBucket` ETS backend letting far more than `refill_rate` through. The refill clock advanced by a whole number of milliseconds, rounded down, so part of each elapsed stretch was credited again on the next hit. At `refill_rate: 600` a caller hitting in a tight loop got about 1000 hits per second, and above 1000 tokens per second, where a token is worth less than a millisecond, the clock did not move at all and the limiter was effectively off (over a million hits in half a second at `refill_rate: 1500`, `capacity: 10`). Present since 7.5.0. The clock now advances by the exact time credited. (#222)
- Fix Atomic `TokenBucket` refilling in whole seconds, which capped sustained throughput at `capacity` tokens per second when `refill_rate > capacity` and delivered tokens in a lump at each second boundary. It now refills by the millisecond and keeps fractions of a token, so its `{:deny, ms}` value is exact to the millisecond (e.g. 19 at `refill_rate: 55`). Buckets held in memory across a hot code upgrade start over full. (#222)
- Fix `LeakyBucket` (ETS and Atomic backends) raising the level, and `TokenBucket` ETS backend taking tokens away, when the stored clock was ahead of the caller's. That happens when a concurrent hit reads the time later or the wall clock steps back; the negative elapsed time was applied as a negative leak or refill. It now counts as no time elapsed, and a `TokenBucket` (both backends) that denies in that state includes the time until the stored clock is reached in its `{:deny, ms}` value, since nothing refills before then. (#222)

## 7.5.1 - 2026-10-26

- Fix `SlidingWindow` ETS backend counting denied hits. A denied hit stayed in the window, so callers that slept for `retry_after` and retried at staggered moments kept the window full and were denied forever. Denied hits are now removed from the window. **Behaviour change:** a client that keeps hitting after being denied no longer extends its own block; the ETS backend now matches the Redis backend here. (#210)
- Fix `SlidingWindow` ETS backend recording at most one hit per microsecond per key. Concurrent hits that landed in the same microsecond shared an ETS key, so the extra ones went unrecorded and could be allowed past the limit. Each hit now gets a unique entry. (#210)
- Fix `SlidingWindow` ETS backend raising `Enum.EmptyError` on the deny path when concurrent denied hits emptied the window; it now returns `{:deny, 1}`. (#210)

## 7.5.0 - 2026-09-02

- Fix race in Atomic `TokenBucket` and `LeakyBucket` where a newly created bucket was published in ETS before its atomic was initialized, so a concurrent hit could read an uninitialized bucket. With `refill_rate: 0` this lost a hit. The atomic is now initialized before it is inserted. (#202)
- Fix `TokenBucket` ETS backend discarding the sub-token refill remainder on every allowed hit. Callers hitting faster than one token period never refilled, and callers paced at exactly the refill rate slowly starved. The stored clock now advances only by the time whose tokens were credited, so the remainder carries into the next hit. (#197)
- Fix `TokenBucket` ETS backend returning a flat `{:deny, 1000}`; it now returns the real time in milliseconds until the bucket holds enough tokens to pay the cost, consistent with the other algorithms. **Behaviour change:** denied callers that sleep on this value will now retry much sooner (e.g. 19ms at `refill_rate: 55` instead of 1000ms). Code that converts it to a `retry-after` header should round up and floor at 1 second; the tutorial examples were updated accordingly. (#198)
- Add `mix hammer.install` Igniter task (`mix igniter.install hammer`) that generates a `MyApp.RateLimit` module and adds it to the supervision tree. Supports `--backend ets|atomic|redis`; `redis` also adds the `hammer_backend_redis` dependency. Igniter is an optional dependency. (#157)

## 7.4.1 - 2026-08-28

- Fix `TokenBucket` ETS backend refill using whole-second resolution, which capped sustained throughput at `capacity` tokens/sec when `refill_rate > capacity`. Refill now uses millisecond resolution. (#192)

## 7.4.0 - 2026-05-19

- Add `:fix_window_per_key` algorithm for ETS and Atomic backends — a fixed-window variant whose window is anchored to first hit per key instead of a globally-aligned wall-clock epoch. Same one-entry-per-key memory profile as `:fix_window`. The 2x boundary burst is still possible per key, but boundaries are no longer globally synchronized. (#181)

## 7.3.0 - 2026-03-31

- Add `expires_at/2` API for fix_window algorithm (#178)
- Add `before_clean` callback on bucket expiry (#177)
- Fix timestamp unit mismatch in `TokenBucket` and `LeakyBucket` `clean/1` (#176)
- Fix race condition between `insert_new` and `lookup` in ETS `hit/5` (#175)

## 7.2.0 - 2026-02-03

- Fix race condition in `TokenBucket` and `LeakyBucket` atomics backends by using compare-and-swap (CAS) with packed 64-bit values (#169)
- Drop Elixir 1.14 support (#169)
- Add Elixir 1.19 / OTP 28 support (#169)
- Rename internal `:algorithm` option to `:algorithm_module` in Atomic backend for clarity (#170)

## 7.1.0 - 2025-07-18

- Fix key type inconsistency in backend implementations - all backends now accept `term()` keys instead of `String.t()` (#143)
- Add comprehensive test coverage for various key types (atoms, tuples, integers, lists, maps)
- Fix race conditions in atomic backend tests (FixWindow, LeakyBucket, TokenBucket)
- Replace timing-dependent tests with polling-based `eventually` helper for better CI reliability
- Add documentation warning about Redis backend string key requirement
- Fix typo in `inc/3` optional callback documentation (#142)

## 7.0.1 - 2025-03-04

- Fix race condition in Atomic backends during creation of key.

## 7.0.0 - 2025-02-06

- Release candidate for 7.0.0. See [./guides/upgrade-v7.md] for upgrade instructions.

## 7.0.0-rc.4 - 2025-01-06

- Fix Token bucket to respect custom cost

## 7.0.0-rc.3 - 2024-12-18

- Fix regression to support other backends

## 7.0.0-rc.2 - 2024-12-17

- Fix type specs for ETS backends
- Adds Atomic backends and possible algorithms
- Added `:algorithm` option to the Atomic backend with support for:
  - `:fix_window` (default) - Fixed time window rate limiting
  - `:leaky_bucket` - Constant rate limiting with burst capacity
  - `:token_bucket` - Token-based rate limiting with burst capacity
- Add benchmarks file and run them with `bench`

## 7.0.0-rc.1 - 2024-12-13

- Improved API a little more. Should be compatibe with previous RC
  - Made ETS backend more flexible with `:algorithm` option
  - Added `:key_older_than` option to the ETS backend
- Added `:algorithm` option to the ETS backend with support for:
  - `:fix_window` (default) - Fixed time window rate limiting
  - `:sliding_window` - Sliding time window for smoother rate limiting
  - `:leaky_bucket` - Constant rate limiting with burst capacity
  - `:token_bucket` - Token-based rate limiting with burst capacity

## 7.0.0-rc.0 - 2024-12-13

- Breaking change. Completely new API. Consider upgrading if you are experiencing performance or usability problems with Hammer v6. See [./guides/upgrade-v7.md] for upgrade instructions. https://github.com/ExHammer/hammer/pull/104
- Hammer.Plug has been removed. See documentation for using Hammer as a plug in Phoenix.

## 6.2.1 - 2024-02-23

- Fix issue in OTP 26 and Elixir 1.15 by not using to_existing_atom in configuration

### Changed

## 6.2.0 - 2024-01-31

- Ensure Elixir version is ~> 1.13 https://github.com/ExHammer/hammer/pull/79.

## 6.1.0 - 2022-06-13

### Changed

- Updgrade dependency packages
- Merged https://github.com/ExHammer/hammer/pull/41 resulting in ETC without GenServer (and therefore better performance)
- Merged https://github.com/ExHammer/hammer/pull/46 remove additional whitespace
- Updated Docs based on https://github.com/ExHammer/hammer/pull/45
- Adds CREDITS.md

## 6.0.0 - 2018-10-12

### Changed

- Change the `ETS` backend to throw an error if either `expiry_ms` or
  `cleanup_interval_ms` config values are missing. This should have been fixed
  ages ago.
- Default `:pool_max_overflow` changed to `0`. It's a better default, given
  that some users have seen weird errors when using a higher overflow.
  In general, capacity should be increased by using a higher `:pool_size` instead
- Changed how the ETS backend does cleanups of data, should be more performant.


## 5.0.0 - 2018-05-18

### Added

- A new `check_rate_inc` function, which allows the caller to specify the
  integer with which to increment the bucket by. This is useful for limiting
  APIs which have some notion of "cost" per call.


## 4.0.0 - 2018-04-23

### Changed

- Use a worker-pool for the backend (via poolboy),
  this avoids bottle-necking all traffic through a single hammer
  process, thus improving throughput for the system overall

### Added

- New configuration options for backends:
  - `:pool_size`, determines the number of workers in the pool (default 4)
  - `:pool_max_overflow`, maximum extra workers to be spawned when the
    system is under pressure (default 4)
- Multiple instances of the same backend! You can now have two ETS backends,
  fifteen Redis's, whatever you want


## 3.0.0 - 2018-02-20

### Changed

- Require elixir >= 1.6
- Use a more sane supervision tree structure


## 2.1.0 2017-11-25

### Changed

- Add option to use more than one backend
- Add option to suppress all logging


## 2.0.0 - 2017-09-24

### Changed

- New, simpler API
  - No longer need to start backend processes manually
  - Call `Hammer.check_rate` directly, rather than `use`ing a macro
- Hammer is now an OTP application, configured via `Mix.Config`


## 1.0.0 - 2017-08-22

### Added
- Formalise backend API in `Hammer.Backend` behaviour


## 0.2.1 - 2017-08-10

### Changed

- Minor fixes
