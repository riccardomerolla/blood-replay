# replay

Record the calls a [Blood](https://github.com/anomalyco/blood) service receives, then replay them
in tests without the real service.

Early and experimental. The recording format can change before 1.0: see the
[changelog](CHANGELOG.md).

| replay | Blood |
|---|---|
| 0.2.0 | 0.0.25 |
| 0.1.0 | 0.0.25 |

CI runs that Blood version on Linux and macOS. Blood itself is pre-alpha, so other versions may not
work. A weekly job runs the same checks on the newest Blood release, as an early warning.

## Install

```sh
blood pkg add github:riccardomerolla/blood-replay@v0.2.0 --name replay
```

## Use

Add `@derive(replay.Replay)` to a service. It writes two layers:

- `Prices.Record` passes each call to the real service and saves it on a tape.
- `Prices.Replay` answers from the tape and never calls the real service.

```blood
namespace demo

@derive(std.Json)
pub struct Missing {}

@derive(replay.Replay)
pub service Prices {
    fn price(code: str) -> u32 fails { Missing }
}

pub layer Prices.Sample: Prices {
    fn price(code: str) -> u32 fails { Missing } {
        if code == "pen" { return 12 }
        fail Missing {}
    }
}

test "replays a recording" {
    let empty: Vec<replay.Call> = []
    let calls = provide { replay.Tape.Memory(empty), Prices.Sample, Prices.Record } {
        assert (Prices.price("pen") ?? 0) == 12
        assert (Prices.price("pad") ?? 0) == 0
        replay.Tape.calls()
    }
    provide { replay.Tape.Memory(calls), Prices.Replay } {
        assert (Prices.price("pen") ?? 0) == 12
        assert (Prices.price("pad") ?? 0) == 0
    }
}
```

Typed failures are recorded and replayed too, including operations that can fail with several error
types: see `examples/basic/orders.blood`. If you rename an error type or a service, record
again: recordings store their full names.

`replay.Call` derives `std.Json`, so you can save a
recording to a file: see `examples/basic/agent_tests.blood`, which records a model and a tool service on
one tape.

## A real HTTP call

`examples/releases/` records one HTTPS request to GitHub's API and replays it offline. It shows three things
worth copying:

- **Wrap the client in a small service of your own.** `http.Client` belongs to another package, so you
  can't derive on it.
- **Return only the fields you use.** Everything else in the response stays out of the recording.
- **Turn the client's error into a small type.** `http.ClientError` can't be saved as JSON.

`blood run releases.main` records again. The tests never use the network.

## When calls differ

Calls must arrive in the recorded order, to the same service and operation, with the same
arguments. If not, the test ends at once,
even when the code under test handles the service's errors:

```text
replay: call 2 to demo.Prices.price does not match the recording: argument "code" differs
```

Values are left out, because test logs are often public. To see them while debugging, call
`replay.Tape.show_values()` at the start of the block:

```text
... argument "code" was "pad", now "bag"
```

Arguments marked as [secret](#secrets) are never shown.

An extra call ends the test too. So does a missing one, when the tape's `provide` block ends:

```text
replay: 1 recorded call was never made, starting with call 2 to demo.Prices.price
```

If the block fails with an error of its own, you see that error instead. `replay.Tape.left()` tells
you how many recorded calls are still to come.

## Secrets

Mark a parameter as secret to keep its value out of the recording:

```blood
@derive(replay.Replay)
pub service Login {
    fn sign_in(user: str, @replay.Replay(secret: true) password: str) -> str fails { Denied }
}
```

The real service still gets the value, but the tape stores `"<secret>"`. Replay then accepts any
value there, so changing a password doesn't break a recording.

The mark covers a whole parameter. Anywhere else, such as on an operation or a struct field, it is
a compile error.

## Limits

- **Recordings hold everything else in plain text**, including results, errors and any argument
  you haven't marked. A secret that the service sends back is recorded. Check a recording before you
  commit it.
- Results, errors and arguments that aren't secret must derive `std.Json`.
- An operation cannot take `mut` parameters or return a view.
- You can't derive on a service you don't own, such as `std.sys.Clock`. Wrap it in a small service
  of your own.
- Tests that replay need the native engine, so property tests that draw from `std.Tape` won't work.
- **Calls made from forked tasks don't replay.** Tasks finish in a different order on each run, so the
  test ends with a mismatch at a different call each time. It never returns a wrong answer.
- **Don't record two services when one calls the other.** If `Outer`'s real layer calls `Inner` and both
  are recorded, the recording can't be replayed: the test ends at call 1. Record only `Outer`.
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
