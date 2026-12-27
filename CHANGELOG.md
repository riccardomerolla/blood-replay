# Changelog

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
