# P4 debugger edge cases

Each case is a triple of a LiveOak program, a debugger command script, and a
byte-for-byte expected transcript. The commands and transcript grammar follow
[the P4 handout](https://www.cs.utexas.edu/~sidchat/cs378h/p4-debugger.pdf).

| Case | What it checks |
| --- | --- |
| [01 · Restart points](test_01_restart_points.gdb) | Restart a debuggee while it is stopped, add a breakpoint to the new process, and run again after exit. Only the surviving numbered points should carry over. |
| [02 · Shared address](test_02_shared_address.gdb) | Add and delete aliases for one machine address during a loop. The last deletion must restore the original instruction, and every call must execute exactly once. |
| [03 · Qualified dispatch](test_03_qualified_dispatch.gdb) | Two methods share the DWARF name `measure`. A base-typed reference dispatches to the override, which calls the base method through `super`. A subsequent call on a base object hits the base definition again. |
| [04 · Slide to statement](test_04_slide_to_statement.gdb) | Move a blank-line request in a loop and a comment-line request in a callee to their first executable statements. The loop point fires twice. |
| [05 · Abort output](test_05_abort_output.gdb) | Continue past a successful first call and into a deliberate null-receiver abort. Restart after exit code 102. Debuggee I/O and the runtime diagnostic go to the debuggee output file. |
| [06 · Watch slot reuse](test_06_watch_slot_reuse.gdb) | Occupy all four slots with integer locals, replace one while stopped, check old/new values and write lines, then release the local slots and watch a field. Writes to deleted targets must be silent. |
| [07 · Recursive frames](test_07_recursive_frames.gdb) | Unwind alternating recursive methods with repeated physical return sites. Check each frame's arguments, omission of the receiver and runtime frames, and a fresh backtrace after recursion returns. |
| [08 · Step and mutate](test_08_step_and_mutate.gdb) | Step into one call, step one instruction, and step over the next call. Edit a parameter, an object field, a register, and a boolean local. Check a signed memory read, a string, and the dynamic type of a base-typed local. The edits change the exit code from 0 to 18. |

## Run on x86-64 Linux

Set `compiler`, `runtime`, and `debugger` to the paths to your built
`lo-compiler`, `liblo_runtime.a`, and `lo-debugger`. Run from this directory.

```sh
build=$(mktemp -d)
for program in test_*.lo; do
    name=${program%.lo}
    if "$compiler" --native "$program" "$build/$name" --runtime "$runtime" -g &&
        "$debugger" --batch "$name.gdb" --output "$build/$name.debuggee" \
            "$build/$name" > "$build/$name.actual" &&
        diff -u "$name.golden" "$build/$name.actual"; then
        printf 'PASS %s\n' "$name"
    else
        printf 'FAIL %s\n' "$name"
    fi
done
```

## Baseline results

The eight programs passed DWARF verification and returned their declared exit
codes in an x86-64 Linux VM. Cases 01–05 matched their transcripts with
[the stacked debugger at `e80a81f`](https://github.com/Sarthak-Dayal/lo-runtime/commit/e80a81f1180b167ac9db98ed36928bf19321befb)
and [the `-g` compiler at `d0d3e60`](https://github.com/Sarthak-Dayal/lo-runtime/commit/d0d3e60f0589d1f21d9140a4dcf77f54b6642b0c).
The debugger exited 101 on case 06 at `watch`, case 07 at `backtrace`, and case
08 at `step`. Each command reached a `todo!` handler.

The goldens use GDB 15.2 stops and values, normalized to the P4 grammar. The
qualified method names were checked against ELF symbols and the corresponding
source stops. For the typed examples, GDB was also used to inspect object
fields, the dynamic class descriptor, and string contents. GDB software
watchpoints confirmed case 06's write sites and old/new values. The VM stalled
during the hardware-watchpoint run, so slot reuse still needs verification on
the course host.
