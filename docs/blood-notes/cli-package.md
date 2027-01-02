# `cli` is part of the toolchain

Use `cli.parse` and `@derive(cli.Command)` without a `Dep`. `blood pkg add cli` is refused ("reserved"), and a `Dep { name: "cli" }` fails the lock.
