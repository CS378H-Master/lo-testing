# p4-debugger-tests — Project 4 conformance triples

Each triple is one LO program, one command script and one golden transcript:

| File | Role |
|---|---|
| `<name>.lo` | the debuggee, in the usual header-comment format (`// good test case` with `// main method return value: N`, or `// runtime abort test case` with the expected exit code and stderr substring) |
| `<name>.script` | the command script, one command per line, in the handout's command syntax |
| `<name>.transcript` | the golden transcript, byte for byte what batch mode must print |
| `<name>.input.txt` | the program's stdin, when it reads any |
| `<name>.expected.out` | the program's stdout, when it prints any |

The grader builds `<name>.lo` with your compiler's `-g` mode (`lo-emit-asm-debug`), assembles it with
`as --64 --gdwarf-5` (or `nasm -f elf64`), links it against your runtime archive with `cc -no-pie`,
checks that the binary still produces the header's exit code and stdout and that
`llvm-dwarfdump --verify` is clean, then runs `lo-debug <name>.script <binary>` with stdin attached to
`<name>.input.txt` (or `/dev/null`) and compares stdout with `<name>.transcript`. Trailing whitespace
at the very end of the transcript is ignored; nothing else is.

## How the goldens were made

With `lo-debugger-oracle` (`tools/README.md` points at it): stock gdb 12.1 driven to accept this
command set and print this grammar, run inside the course grading image. gdb decides the behaviour
(where execution stops, the values, the frame order); the grammar decides the rendering. Each golden
was recorded twice and reviewed against its program by hand. Use the same tool to record goldens for
the triples your team authors.

## Rules your batch mode must follow

- **stdin** is inherited by the debuggee: your debugger must not read or close it before launching
  the program. `test_6_echo_int` depends on this.
- **The debuggee's stdout is not part of the transcript.** Your batch mode must keep the program's
  output off fd 1 (redirect it to `/dev/null` or to stderr). `test_3_hello_world` and
  `test_6_echo_int` depend on this.
- The debuggee's stderr and your own diagnostics may go to stderr; stderr is not compared.
- Only stdout is graded. A nonzero exit status from your debugger does not fail a matching
  transcript.

## Conventions the goldens follow

These are the choices a debugger has to make that the handout's grammar leaves open. The goldens
make them as follows; the oracle's README states the same list with more detail.

1. `Hit breakpoint` and `Stopped:` name the line-table row whose address equals the pc exactly.
   `FILE` is the base name of the source file.
2. `break <function>` means the function's first statement: the first line-table row inside the
   subprogram (the `prologue_end` row). The name is the subprogram's `DW_AT_name`; a constructor is
   named after its class. Graded scripts never use a name shared by two methods or constructors.
3. `break <file>:<line>` is only used on lines that have a row.
4. `step` and `next` single-step until the pc is exactly the start of a row whose (function, line)
   differs from where the step began or that belongs to a different frame. So: returning from a
   method continues to the caller's *next* row; `step` over `new C(...)` stops in the constructor's
   first statement; `next` finishes a call it steps into unless a breakpoint or watchpoint inside it
   fires first. Graded scripts use `continue`, never `step`/`next`, past the return of `Main.main`.
5. A watchpoint stop names the line containing the pc after the write (the row at or before it),
   so a write that ends a statement reports the next statement's line. Both a watchpoint and a
   breakpoint that fire on the same instruction are reported, in numbering order. A write that
   leaves the value unchanged is not reported (gdb's rule); graded scripts never depend on it, so
   every watched write in the corpus changes the value.
6. Breakpoints and watchpoints share one numbering from 1, in the order set.
7. Backtraces list LO methods and constructors only, newest first from `#0`; runtime, libc and
   C-entry frames are omitted. A caller's line is the line of its call. `ARGS` are `name=V`
   separated by `, `, omit `this`, and show non-null references as `<heap>`.
8. `info locals` lists locals in declaration order, never parameters or `this`; a method with no
   locals prints `No locals.`.
9. Values: `int` as signed decimal; `bool` as `true`/`false`; `String` as its contents in double
   quotes; `null`; an object as `Class@<heap> (f = V, ...)` with its *dynamic* class and its fields in
   declaration order, inherited fields first. Inside that list a reference prints as `Class@<heap>`,
   a `String` prints its contents, and a class with no fields prints as `Class@<heap>`. A local that
   has not been assigned yet reads as its zero value (`null`, `0`, `false`), as in the handout's
   `c = null` example.
10. Exit codes are decimal: `Debuggee exited with code 48`. Runtime aborts exit with the runtime's
    code (`dbg_abort`: 102).

Not used in graded scripts, although the handout lists them: `break *<address>` and `stepi` (their
output depends on each compiler's code layout) and `print $<register>` (register contents depend on
each compiler's allocation). Exercise them in your own triples.

## Coverage

| Feature | Triples |
|---|---|
| break by `file:line` | test_18, test_39, test_46, test_9_null_field_default, test_7_multiple_constructors, test_2_super_method_basic, test_6_echo_int, test_3_hello_world, dbg_strings, dbg_dyntype, dbg_nested_null, dbg_set_var, dbg_xmem, dbg_watch_field, dbg_watch_local, dbg_numbering, dbg_abort, dbg_bool_int |
| break by function / constructor name | test_16, test_38, test_47, dbg_recursion, dbg_step_ctor, dbg_next_loop, dbg_many_args, dbg_xmem (`Pair`) |
| run to exit; runtime-abort exit code | all; dbg_abort |
| `next` over calls and through a loop | test_16, test_47, dbg_next_loop, dbg_many_args, dbg_set_var, dbg_numbering |
| `step` into a method, a constructor, an overriding method | dbg_step_ctor, dbg_dyntype, test_2_super_method_basic, dbg_set_var |
| stepping out to the caller's next row | dbg_step_ctor, dbg_dyntype, dbg_numbering, test_7_multiple_constructors |
| backtrace through recursion (depth ≥ 4) | dbg_recursion (6 frames), test_46 |
| backtrace `ARGS` of every type; frames through an allocation thunk | dbg_many_args, dbg_recursion, test_47, dbg_xmem |
| `info locals`, including `No locals.` | test_38, test_39, test_47, dbg_recursion, dbg_strings, dbg_nested_null, dbg_many_args, dbg_bool_int, dbg_dyntype |
| `print` int / negative int / bool / String / object / null / nested / inherited fields | dbg_bool_int, test_39, dbg_strings, dbg_nested_null, test_9_null_field_default, dbg_dyntype, test_47 |
| `print obj.field`, `print this.field`, cast expressions | test_39, dbg_nested_null, test_47, dbg_set_var, dbg_xmem |
| `x/1dw` | dbg_xmem |
| `set var` on a local and on a field, observed in the exit code | dbg_set_var |
| `watch` a field, a local; `delete`; shared numbering | dbg_watch_field, dbg_watch_local, dbg_numbering |
| watchpoint interrupting `next` | dbg_numbering |
| stdin inheritance; debuggee output kept out of the transcript | test_6_echo_int; test_3_hello_world, test_6_echo_int |
