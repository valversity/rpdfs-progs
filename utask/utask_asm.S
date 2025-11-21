/* SPDX-License-Identifier: GPL-2.0 */

#include "utask_defs.h"
#include "utask_gen_defs.h"

.text
.align 8

#
# Our called functions that switch stacks look like functions to the
# caller, but jump to the return path from one of our functions in the
# new stack.  That returned-to code can clobber the callee-saved
# registers because it thinks it has saved them in its function prologue
# and epilogue.  So we save and restore them as we switch to and from
# stacks.
#
# ``Registers %rbp, %rbx and %r12 through %r15 "belong" to the calling
# function and the called function is required to preserve their
# values.'' -- x86_64 ABI.
#
.macro push_callee_saved
	stp	x19, x20, [sp, #-16]!
	stp	x21, x22, [sp, #-16]!
	stp	x23, x24, [sp, #-16]!
	stp	x25, x26, [sp, #-16]!
	stp	x27, x28, [sp, #-16]!
	stp	x29, x30, [sp, #-16]!
.endm

.macro pop_callee_saved
	ldp	x29, x30, [sp], #16
	ldp	x27, x28, [sp], #16
	ldp	x25, x26, [sp], #16
	ldp	x23, x24, [sp], #16
	ldp	x21, x22, [sp], #16
	ldp	x19, x20, [sp], #16
.endm

#
# set x9 to the address of the utask struct found at the base of the
# stack.
#
.macro load_utask_x9
	mov	x9, sp
	mov	x10, #UTASK_STACK_BASE_MASK
	and	x9, x9, x10
	mov	x10, #(UTASK_STACK_SIZE - UTASK_ASM_SIZEOF_UTASK)
	add	x9, x9, x10
.endm

#
# int utask_switch_to(utask *utask /* x0 */);
#
# Resume execution of a utask that was previously stopped by switching
# from the scheduler's stack to the task's.
#
# Save the calling scheduler's stack pointer, restore the utask's stack
# pointer, and return into the address that the utask saved as they
# last called _switch_from.
#
# The ret here is returning to the caller of _switch_from, which is void,
# so we don't set a return code.
#
.globl utask_switch_to
.type utask_switch_to, @function
utask_switch_to:
	push_callee_saved
	// store scheduler/caller sp into utask struct at x0
	mov x9, x0
	add x9, x9, UTASK_ASM_OFFSETOF_SCHED_SP
	mov x10, sp
	str x10, [x9]

	// load utask sp from utask struct into sp
	mov x9, x0
	add x9, x9, UTASK_ASM_OFFSETOF_SP
	ldr x10, [x9]
	mov sp, x10

	pop_callee_saved
	ret

#
# void utask_switch_from(void)
#
# Pause execution of a utask by switching from the task's stack to the
# scheduler's.
#
# Save the utask's stack, restore the scheduler's, and return into it.
#
# The ret here is returning to the caller of _switch_to and we set the
# code to indicate that the utask scheduled and still running.
#
.globl utask_switch_from
.type utask_switch_from, @function
utask_switch_from:
	push_callee_saved
	load_utask_x9 // load the calling utask's utask struct into x9

	// store the utask sp into utask struct
	mov x10, x9
	add x10, x10, UTASK_ASM_OFFSETOF_SP // add the utask sp offset
	mov x11, sp
	str x11, [x10] // store sp in utask sp

	// load the scheduler sp into the sp of the utask struct in x9
	mov x10, x9
	add x10, x10, UTASK_ASM_OFFSETOF_SCHED_SP // add the sched sp offset
	ldr x11, [x10]
	mov sp, x11

	pop_callee_saved
	mov x0, UTASK_RET_SCHEDULED
	ret

#
# void utask_finish(void)
#
# Stop execution of a utask and return to the scheduler, but return a
# status that indicates that the utask should be destroyed.
#
# This is called by the _entry that calls the utask fn after it returns,
# we're the highest frame on the stack and have no state.
#
.globl utask_finish
.type utask_finish, @function
utask_finish:
	// load scheduler sp out of utask struct into sp
	load_utask_x9
	add x9, x9, UTASK_ASM_OFFSETOF_SCHED_SP // add the sched sp offset
	ldr x10, [x9]
	mov sp, x10
	pop_callee_saved
	mov x0, UTASK_RET_FINISHED // return UTASK_RET_FINISHED
	ret
