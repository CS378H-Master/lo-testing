break test_08_step_and_mutate.lo:29
run
step
info locals
set var delta = -4
set var this.value = 11
x/1dw (char*)this + 16
stepi
break test_08_step_and_mutate.lo:30
delete 1
continue
next
print first
print second
print tag
print gauge
set var $rax = -9
print $rax
set var enabled = true
print enabled
continue
