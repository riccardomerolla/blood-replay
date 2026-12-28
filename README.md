# replay

Record the calls a [Blood](https://github.com/anomalyco/blood) service receives, then replay them
in tests without the real service.

Early and experimental. The recording format can change before 1.0: see the
[changelog](CHANGELOG.md).

| replay | Blood |
|---|---|
| 0.5.1 | 0.0.25 |
| 0.5.0 | 0.0.25 |
| 0.4.0 | 0.0.25 |
| 0.3.1 | 0.0.25 |
| 0.3.0 | 0.0.25 |
| 0.2.0 | 0.0.25 |
| 0.1.0 | 0.0.25 |

CI runs that Blood version on Linux and macOS. Blood itself is pre-alpha, so other versions may not
work. A weekly job runs the same checks on the newest Blood release, as an early warning.

## Install

```sh
blood pkg add github:riccardomerolla/blood-replay@v0.5.1 --name replay --caps=Fs --caps=Env
```

The two grants let the library read and write recordings (`Fs`) and read `REPLAY` (`Env`). Without
them, Blood refuses your tests with `service_wiring`.

## Use

Add `@derive(replay.Replay)` to a service. In a test, put the tape and the derived `Taped` layer
beside the real one:

```blood
namespace demo

@derive(Eq, Show, std.Json)
pub struct Release { pub tag_name: str }

@derive(Copy, Eq, Show, std.Json)
pub struct NoAnswer {}

@derive(replay.Replay)
pub service GitHub {
    fn latest(repo: str) -> Release fails { NoAnswer }
}

// Yours: the layer that makes the real request.
pub layer GitHub.Live: GitHub needs { http.Client } { .. }

test "reads the latest release" {
    provide { std.sys.Host } {
        let mode = replay.mode()
        provide { http.Client.Host, GitHub.Live, replay.Tape.File("recordings/latest.json", mode), GitHub.Taped } {
            assert GitHub.latest("anomalyco/blood")?.tag_name == "v0.0.25"
        }
    }
}
```

Record once, then commit the file:

```sh
REPLAY=record blood test -k "latest release"   # calls the real service, writes recordings/latest.json
blood test                                     # from now on: answers from the file
```

The test is the same in both runs. `replay.mode()` reads `REPLAY`: `record` records, unset replays,
and anything else ends the test. Without `REPLAY=record`, the real service is never called, so CI
can't record by accident.

- Paths start at the folder that holds `workspace.blood`, wherever you run `blood test`.
- Give each test a file of its own.
- `REPLAY=record blood test` without `-k` records every test again.
- Put `Tape.File` in the test's own `provide`. Blood refuses it inside a closure.

`examples/releases/` is this example in full, with a real request to GitHub's API.

### The recording

Plain JSON, meant to be read in a review:

```json
{
  "format": 4,
  "calls": [
    {
      "service": "demo.GitHub",
      "op": "latest",
      "args": {
        "repo": "anomalyco/blood"
      },
      "value": {
        "tag_name": "v0.0.25"
      }
    }
  ]
}
```

A call that failed also has `"error"`, the full name of the error type, and its `value` is the
error. If you rename an error type, a service or a parameter, record again.

### When a recording run fails

Each finished call is written to `recordings/latest.json.partial`. The file replaces
`recordings/latest.json` only when the test passes. So a failed run keeps the old recording, and you
can read what the real service answered in the `.partial` file.

A run that records nothing ends the test: most often a service's `.Taped` layer is missing from the
`provide` list.

### Without the real service

`GitHub.Replay` needs only the tape, so the test can't reach the real service at all. Use it where
the real layer can't be built without a key or the network:

```blood
provide { std.sys.Host, replay.Tape.File("recordings/latest.json", .Replay), GitHub.Replay } { .. }
```

### Without files

`std.sys.MemFs` keeps the recording in memory. `examples/basic/` tests every example this way:

```blood
provide { std.sys.MemFs } {
    provide { replay.Tape.File("prices.json", .Record), Prices.Sample, Prices.Taped } { assert total("pad") == 12 }
    provide { replay.Tape.File("prices.json", .Replay), Prices.Replay } { assert total("pad") == 12 }
}
```

Several services share a tape when you list each one's layer: see `examples/basic/agent_tests.blood`.
Operations that fail with several error types work too: see `examples/basic/orders.blood`.

## Wrap services you don't own

`http.Client` belongs to another package, so you can't derive on it. `examples/releases/` shows
what to do instead:

- **Wrap the client in a small service of your own.**
- **Return only the fields you use.** Everything else in the response stays out of the recording.
- **Turn the client's error into a small type.** `http.ClientError` can't be saved as JSON.

## When calls differ

Calls must arrive in the recorded order, to the same service and operation, with the same
arguments. If not, the test ends at once, even when the code under test handles the service's errors:

```text
replay: call 3 to agent.Model.complete does not match the recording: argument "history" differs at [2].text
```

Values are left out, because test logs are often public. To see them while debugging, call
`replay.Tape.show_values()` at the start of the block:

```text
... argument "history" at [2].text was "sunny", now "rain"
```

Arguments marked as [secret](#secrets) are never shown.

An extra call ends the test too. So does a missing one, when the tape's `provide` block ends:

```text
replay: 1 recorded call was never made, starting with call 2 to demo.Prices.price
```

If the block fails with an error of its own, you see that error instead.

A missing recording, an empty one, or one made by an older version also ends the test, and says
what to run:

```text
replay: there is no recording at recordings/latest.json. Run the test once with REPLAY=record to make it
```

## Calls from several tasks

Calls that the test's own task makes must come in the recorded order. Calls that forked tasks make,
through `fork`, `all` and the like, finish in a different order on every run, so replay matches
each one to a recorded call with the same service, operation and arguments. Nothing needs switching
on:

```blood
provide { std.tasks.PoolTasks, replay.Tape.File("recordings/sizes.json", mode), Lookup.Sample, Lookup.Taped } {
    assert sizes() == 10   // logs, looks up four names at once, logs the total
}
```

In the file, such a call has `"forked": true`. A forked call that no recorded call matches ends the
test, and so does a recorded call that is never made.

If two forked calls have the same arguments but get different answers, the recording run ends:
replay could not tell which answer belongs to which task. See `examples/basic/parallel.blood`.

## Secrets

Mark what must stay out of the recording: a parameter, or a `str` field of a struct that an
operation takes, returns or fails with.

```blood
@derive(Eq, Show, std.Json)
pub struct Session { pub user: str, @replay.Replay(secret: true) pub token: str }

@derive(replay.Replay)
pub service Store {
    fn sign_in(user: str, @replay.Replay(secret: true) password: str) -> Session fails { Denied }
    fn orders(auth: str) -> Vec<str>
}
```

The real service still gets the real values. The file stores `"<secret>"` in their place:

```json
{ "service": "demo.Store", "op": "sign_in", "args": { "user": "ana", "password": "<secret>" },
  "value": { "user": "ana", "token": "<secret>" } },
{ "service": "demo.Store", "op": "orders", "args": { "auth": "Bearer <secret>" }, "value": ["pen", "pad"] }
```

- **A secret is hidden wherever it appears.** `orders` has no mark, but its `auth` argument carries
  the token, so the token is hidden there too.
- **Replay accepts any value for a marked parameter,** so changing a password doesn't break a
  recording.
- **Replay hands back the placeholder.** While replaying, `session.token` is `"<secret>"`. Code that
  passes it on still matches. Code that looks inside a secret can't be tested from a recording.
- **A secret that was recorded before the tape knew it** ends the recording run and names the call.
  Mark it there too.

Where a mark would do nothing, it is a compile error: on an operation, a service, a type, a variant,
a field that isn't a `str`, or a field inside a list, an option, a tuple or an enum. See
`examples/basic/session.blood`.

## Limits

- **Recordings hold everything you haven't marked in plain text.** Check a recording before you
  commit it, and the `.partial` file too if you keep one.
- **Hiding works on text values.** A secret shorter than 8 characters is hidden only where it is a
  whole value, not inside longer text. A marked parameter that isn't a `str` is hidden only as that
  parameter. The keys of a map are never hidden.
- **Any value equal to a secret is hidden**, marked or not. If a user is named like their password,
  the name is recorded as `"<secret>"` too.
- Results, errors and arguments that aren't secret must derive `std.Json`.
- An operation cannot take `mut` parameters or return a view.
- You can't derive on a service you don't own, such as `std.sys.Clock`. Wrap it in a small service
  of your own.
- Calls from forked tasks are matched by their arguments, not by their order. Not tested: `race`,
  timeouts, cancelled tasks and `par_map`.
- When a recorded service's real layer calls another recorded service, only the outer call is
  recorded. Replay answers the outer call and never makes the inner one.
- Tests that replay need the native engine, so property tests that draw from `std.Tape` won't work.
- Not tested: streaming and generic services.

## Work on it

```sh
blood test
blood check && blood lint
tests/refusals/check.sh   # mistakes that must not compile
```

| Folder | What it holds |
|---|---|
| `src/` | The library |
| `examples/basic/` | Example services and their tests |
| `examples/releases/` | The HTTPS example |
| `tests/stop_tests/` | Tests for replay ending a test |
| `tests/refusals/` | Mistakes that must not compile |

The examples and `stop_tests` are packages of their own, so the library itself needs neither the HTTP
client nor C access. The first `blood test` here downloads Blood's HTTP package.

## Licence

[MIT](LICENSE)
