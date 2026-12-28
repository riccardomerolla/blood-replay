# Changelog

## 0.5.1

Tested with Blood 0.0.25. Recordings in format 3, made with 0.3, 0.4 and 0.5.0, still load.

- Changed: recordings are written in format 4. Versions before 0.5 refuse such a file with a clear
  message. Before, they would have loaded it, dropped `"forked": true` and ended the test with a
  mismatch in the order of calls.

## 0.5.0

Tested with Blood 0.0.25. Recordings made with 0.3 and 0.4 still load.

- New: calls from forked tasks replay. They are matched by service, operation and arguments, in
  any order, while the calls of the test's own task stay in the recorded order. Before, such a test
  ended with a mismatch at a different call on each run.
- New: a `shareable` service can derive `Replay`. `replay.Tape` is now `shareable`.
- New: a recorded call from a forked task has `"forked": true` in the file.
- New: two forked calls with the same arguments and different answers end the recording run.
- Not tested: `race`, timeouts, cancelled tasks and `par_map`.

## 0.4.0

Tested with Blood 0.0.25. Recordings made with 0.3 still load.

- New: `@replay.Replay(secret: true)` also works on a `str` field of a struct that an operation
  takes, returns or fails with. A token that the service sends back stays out of the recording.
- New: once the tape has seen a secret text, it hides that text wherever else it appears in the
  recording, such as a token inside an `auth` argument that has no mark.
- New: a secret that was already recorded in an earlier call, where it is not marked, ends the
  recording run and names that call.
- New: a mark on a field that isn't a `str`, or inside a list, an option, a tuple or an enum, is a
  compile error.
- Changed: while replaying, a marked field of a result holds `"<secret>"`.
- Changed: `replay.internal` functions take the secrets found in a call. They are not for use in tests.

## 0.3.1

Tested with Blood 0.0.25. No change to the library.

- Fixed: the install command in the README lacked `--caps=Fs --caps=Env`. Without those grants, Blood
  refuses tests that use 0.3.0, because the library reads and writes recordings and reads `REPLAY`.

## 0.3.0

Tested with Blood 0.0.25.

**Recordings made with 0.2.0 no longer load, and the wiring changed. Record again.**

Before:

```blood
let none: Vec<replay.Call> = []
let calls = provide { replay.Tape.Memory(none), Prices.Live, Prices.Record } { ..; replay.Tape.calls() }
// save `calls` yourself, load them yourself, then:
provide { replay.Tape.Memory(calls), Prices.Replay } { .. }
```

After, for both recording and replaying:

```blood
provide { Prices.Live, replay.Tape.File("recordings/prices.json", replay.mode()), Prices.Taped } { .. }
```

- New: `replay.Tape.File(path, mode)` reads and writes the recording. `REPLAY=record blood test`
  records; without it, tests replay and never call the real service.
- New: `S.Taped` records or replays, as the tape says. `S.Replay` stays, and needs only the tape.
- New: recordings have a format number, hold values as JSON and not as JSON inside strings, and
  name each argument.
- New: a failed recording run keeps the old recording, and leaves what it recorded in `<path>.partial`.
- New: a mismatch says where inside an argument: `argument "history" differs at [2].text`.
- New: a value that can't be read back from its own JSON, such as a NaN, ends the recording run.
- Fixed: a recorded service whose real layer calls another recorded service could not be replayed.
- Removed: `S.Record`, `Tape.Memory`, `Tape.calls`, `Tape.left`, `Call`, `Sent`, `SECRET` and the
  public helper functions. For a tape in memory, provide `std.sys.MemFs`.
- `Tape.File` can't be provided inside a closure: Blood refuses that for a layer that needs the file system.

## 0.2.0

Tested with Blood 0.0.25.

**Recordings made with 0.1.0 no longer load. Record again.**

- Fixed: two services on one tape with the same operation name and arguments could replay each
  other's results. Each call now stores its service's full name in `service`.
- Fixed: an ordinary argument with the value `"<secret>"` was treated as a secret. Each call now
  lists its secret arguments in `secret`.
- Changed: `Tape.ShowValues` is gone. Use `Tape.Memory` and call `Tape.show_values()` in the block.
- Changed: messages use full names, such as `examples.Prices.price`.

## 0.1.0

First release. Tested with Blood 0.0.25.
