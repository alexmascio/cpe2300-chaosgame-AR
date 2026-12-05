# ---------------- constants ----------------
    .equ W,        192
    .equ H,        144
    .equ PRESENT,  0x21001008
    .equ KEY_REG,  0x4000002c      # key buffer: next keypress, 0 if none
    .equ SEED_A,   0xACE1

# ---------------- data ----------------
    .data
    .align 2
vertex_table:
    .word  96,   5                 # v0 (x, y)
    .word  10, 138                 # v1
    .word 182, 138                 # v2

# ---------------- code ----------------
    .text
    .globl main
main:                              # must be the first instruction in .text
    li   s0, SEED_A                # s0 = seed

main_loop:
    jal  ra, clear_screen
    mv   s11, s0                   # LFSR state = seed (s11 is the LFSR register)
    li   a0, 1
    jal  ra, chaos_game
    li   t0, PRESENT
    sw   t0, 0(t0)                 # show the finished frame

wait_key:
    jal  ra, key_pressed
    beqz a0, wait_key              # spin until a key is pressed

    jal  ra, lfsr_next
    ori  s0, a0, 1                 # new nonzero seed
    j    main_loop

# chaos_game: 10 warmup jumps + 5000 plotted jumps
chaos_game:
    addi sp, sp, -32
    sw   ra, 0(sp)
    sw   s0, 4(sp)
    sw   s1, 8(sp)
    sw   s2, 12(sp)
    sw   s3, 16(sp)
    sw   s4, 20(sp)

    la   s3, vertex_table
    lw   s0, 0(s3)                 # start on vertex 0
    lw   s1, 4(s3)
    li   s2, 0                     # i = 0
    li   s4, 5010

chaos_loop:
    jal  ra, pick_vertex           # a0 = v (0..2)
    addi a2, a0, 1                 # color = v + 1
    srli t0, a0, 1                # v * 8
    add  a2, a2, t0
    slli t0, a0, 3                 # v * 8
    add  t0, s3, t0
    lw   t1, 0(t0)                 # vertex x
    lw   t2, 4(t0)                 # vertex y

    add  s0, s0, t1
    srai s0, s0, 1                 # x = (x + vx) >> 1
    add  s1, s1, t2
    srai s1, s1, 1                 # y = (y + vy) >> 1

    li   t3, 10
    blt  s2, t3, chaos_skip        # warmup: don't plot first 10

    mv   a0, s0
    mv   a1, s1
    jal  ra, plot_pixel            # a2 already holds color

    andi t0, s2, 31                # i % 32 (mask is 2^k - 1)
    bnez t0, chaos_skip
    li   t0, PRESENT
    sw   t0, 0(t0)                 # every 32nd point: show the frame


chaos_skip:
    addi s2, s2, 1
    blt  s2, s4, chaos_loop

    lw   ra, 0(sp)
    lw   s0, 4(sp)
    lw   s1, 8(sp)
    lw   s2, 12(sp)
    lw   s3, 16(sp)
    lw   s4, 20(sp)
    addi sp, sp, 32
    ret

pick_vertex:                       # returns a0 = 0, 1, or 2
    addi sp, sp, -4
    sw   ra, 0(sp)
pick_retry:
    jal  ra, lfsr_next
    jal  ra, lfsr_next
    andi a0, a0, 3
    li   t0, 3
    beq  a0, t0, pick_retry        # reject 3
    lw   ra, 0(sp)
    addi sp, sp, 4
    ret

lfsr_next:                         # state in s11, taps at bits 0, 2, 3, 5
    srli t0, s11, 2
    xor  t0, s11, t0               # b0 ^ b2
    srli t1, s11, 3
    xor  t0, t0, t1                # ^ b3
    srli t1, s11, 5
    xor  t0, t0, t1                # ^ b5
    andi t0, t0, 1                 # feedback bit
    srli s11, s11, 1
    slli t0, t0, 15
    or   s11, s11, t0              # insert feedback at bit 15
    mv   a0, s11
    ret

plot_pixel:                        # a0 = x, a1 = y, a2 = color
    slli t0, a1, 7                 # y << 7
    slli t1, a1, 6                 # y << 6
    add  t0, t0, t1                # y * 192
    add  t0, t0, a0                # + x
    lui  t1, 0x20000               # FB_BASE
    add  t0, t0, t1
    sb   a2, 0(t0)
    ret

clear_screen:
    lui  t0, 0x20000
    li   t1, 27648                 # 192 * 144
    add  t1, t0, t1
clear_loop:
    sb   x0, 0(t0)
    addi t0, t0, 1
    bltu t0, t1, clear_loop
    ret

key_pressed:
    li   t0, KEY_REG
    lw   t0, 0(t0)
    snez a0, t0
    ret
