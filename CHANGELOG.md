# Changelog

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

- Install with `--caps=Fs --caps=Env`: the library now reads and writes files, and reads `REPLAY`.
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
