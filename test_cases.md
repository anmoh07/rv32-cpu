# RV32I ALU Test Cases

## ADD

- 25 random
- 2 over flow
- 2 under flow (negative numbers)
- 2 Rs1 = rs2
- 2 Rd = rs1
- 2 Rd = rs2
- 2 Rd = rs1 = rs2
- 2 Rd = x0
- 2 rs1 = x0
- 2 rs2 = x0
- 32 1’s added
- 2 Commutativity test: Trying rs1 + rs2, then rs2 + rs1 should yield the same result
- 0 + 0
- 0 + 32 1’s
- `0x7FFF_FFFF` + `0x0000_0001`
- `0xAAAA_AAAA` + `0x5555_5555` (alternating 1s and 0s) to produce `0xFFFFFFFF`
- `0x8000_0000` + FFFF_FFFF = `0x7FFF_FFFF`

## SUB

- 25 random
- 2 over flow (positive subtract negative)
- 2 over flow (negative subtract bigger negative)
- 2 under flow (positive subtract bigger positive)
- 2 under flow (negative subtract bigger positive)
- 2 Rs1 = rs2
- 2 Rd = rs1
- 2 Rd = rs2
- 2 Rd = rs1 = rs2
- 2 Rd = x0
- 2 rs1 = x0
- 2 rs2 = x0
- 2 Anti-commutativity test: rs1 - rs2 should = - (rs2 - rs1)
- 0 - `0x8000_0000` = `0x8000_0000`
- 32 1’s subtracted from each other
- 0 - 0
- 0 - 32 1’s
- 32 1’s - 0
- `0x7FFF_FFFF` - `0x0000_0001`
- `0xAAAA_AAAA` - `0x5555_5555` (alternating 1s and 0s)

## XOR

- 25 random
- 5 rs1 = rs2 (should produce all 0s)
- `0xAAAA_AAAA` ^ `0x5555_5555` = all 1s
- `0x5555_5555` ^ `0xAAAA_AAAA` = all 1s
- 5 rs1 = ~rs2 (should produce all 1s)
- 2 rs1 ^ `0x0000_FFFF` (top two bytes preserved, bottom two inverted)
- 2 rs1 ^ `0x0000_0000` = rs1
- 2 rs1 ^ `0xFFFF_FFFF` = ~rs1
- 2 Rd = rs1
- 2 Rd = rs2
- 2 Rd = rs1 = rs2
- 2 Rd = x0
- 2 Commutativity test: Trying rs1 ^ rs2, then rs2 ^ rs1 should yield the same result

## OR

- 25 random
- 2 rs1 = `0x0000_0000` (rd should be rs2)
- 2 rs2 = `0x0000_0000` (rd should be rs1)
- 2 rs1 = `0xFFFF_FFFF` (rd should be all 1s)
- 2 rs2 = `0xFFFF_FFFF` (rd should be all 1s)
- `0xAAAA_AAAA` | `0x5555_5555` = all 1s
- `0x5555_5555` |  `0xAAAA_AAAA` = all 1s
- 2 Commutativity test: Trying rs1 | rs2, then rs2 | rs1 should yield the same result
- 2 Rd = rs1
- 2 Rd = rs2
- 2 Rd = rs1 = rs2
- 2 Rd = x0
- 2 rs1 = `0x00FF_FFFF` (upper byte of rs2 surrounded by 1s)
- 2 rs2 = `0xFF00_FFFF` (2nd byte of rs1 surrounded by 1s)
- 2 rs1 = `0xFFFF_00FF` (third byte of rs2 surrounded by 1s)
- 2 rs2 = `0xFFFF_FF00` (last byte of rs1 surrounded by 1s)

## AND

- 25 random
- 2 rs1 = `0x0000_0000` (rd should be 0)
- 2 rs2 = `0x0000_0000` (rd should be 0)
- 2 rs1 = `0xFFFF_FFFF` (rd should be rs2)
- 2 rs2 = `0xFFFF_FFFF` (rd should be rs1)
- 2 rs1 = `0xFF00_0000` (upper byte of rs2)
- 2 rs2 = `0x00FF_0000` (2nd byte of rs1)
- 2 rs1 = `0x0000_FF00` (third byte of rs2)
- 2 rs2 = `0x0000_00FF` (last byte of rs1)
- 2 Commutativity test: Trying rs1 & rs2, then rs2 & rs1 should yield the same result
- 2 Rs1 = rs2 (shouldn't change the number)
- 2 Rd = rs1
- 2 Rd = rs2
- 2 Rd = rs1 = rs2
- 2 Rd = x0
- `0xAAAA_AAAA` & `0x5555_5555` = 0
- `0x5555_5555` & `0xAAAA_AAAA` = 0

## SLL

- 25 random
- 2 rs2 = 31 and rs1 != `0x0000_0000` (should still leave the last bit)
- 5 rs2[4:0] = 31 but other numbers are random and rs1 != `0x0000_0000` (should still leave the last bit)
- 2 rs2 = 0 (should do nothing)
- 2 rs2 = 32 (should do nothing)
- 2 rs2 = 64 (should do nothing)
- 2 rs2 = 128 (should do nothing)
- 5 rs2[4:0] = 0 but other numbers are random (should still do nothing)
- 5 rs2[31] = 1 (should ignore the negative and still do a logical shift).
- 2 rs1 = 0 (should remain 0)
- 2 Rd = rs1
- 2 Rd = rs2
- 2 Rd = rs1 = rs2
- 2 Rd = x0
- 2 rs2 = x0
- 2 rs1 = x0 (should stay 0)
- 2 comparing `0x1F` with `0x3F` (should be the same result)
- 2 comparing `0xF` and `0x1F` to see bit 4 is used
- 2 rs1= `0x0000_0001`, rs2[4:0] = 31
- 5 rs1 = `0xXXXX_0000` rs2[4:0] >= 16, should clear (X is non zero)
- 5 rs1 = `0x0000_XXXX` rs2[4:0] = 4, should give `0x000X_XXX0` (X is non zero)
- 5 rs1 = `0x0000_XXXX` rs2[4:0] = 8, should give `0x00XX_XX00` (X is non zero)
- 5 rs1 = `0x0000_XXXX` rs2[4:0] = 12, should give `0x0XXX_X000` (X is non zero)
- 5 rs1 = `0x0000_XXXX` rs2[4:0] = 16, should give `0xXXXX_0000` (X is non zero)

## SRL

- 25 random
- 2 Rd = rs1
- 2 Rd = rs2
- 2 Rd = rs1 = rs2
- 2 Rd = x0
- 2 rs2 = x0
- 2 rs1 = x0 (should stay 0)
- 2 rs1 = `0x0000_0000` (should stay 0)
- 2 rs2 = 0 (should do nothing)
- 2 rs2 = 32 (should do nothing)
- 2 rs2 = 64 (should do nothing)
- 2 rs2 = 128 (should do nothing)
- 5 rs2[4:0] = 0 but other numbers are random (should still do nothing)
- 5 rs2[31] = 1 (should ignore the negative and still do a logical shift according to rs2[4:0])
- 2 comparing `0x1F` with `0x3F` (should be the same result)
- 5 rs1= `0x8000_0000`, rs2[4:0] = 31 (should move 1 to the bit 0 and have the rest of the bits be 0, vary rs2[31:5])
- 5 rs1 = `0x0000_XXXX` rs2[4:0] >= 16, should clear (X is non zero)
- 5 rs1 = `0xXXXX_0000` rs2[4:0] = 4, should give `0x0XXX_X000` (X is non zero)
- 5 rs1 = `0xXXXX_0000` rs2[4:0] = 8, should give `0x00XX_XX00` (X is non zero)
- 5 rs1 = `0xXXXX_0000` rs2[4:0] = 12, should give `0x000X_XXX0` (X is non zero)
- 5 rs1 = `0xXXXX_0000` rs2[4:0] = 16, should give `0x0000_XXXX` (X is non zero)
- 2 comparing `0xF` and `0x1F` to see bit 4 is used
- 1 `0xFFFF_FFFF` >> 1  = `0x7FFF_FFFF` (check to see sign bit isn't preserved)

## SRA

- 25 random
- 2 Rd = rs1
- 2 Rd = rs2
- 2 Rd = rs1 = rs2
- 2 Rd = x0
- 2 rs2 = x0
- 2 rs1 = x0 (should stay 0)
- 2 rs1 = `0x0000_0000` (should stay 0)
- 2 rs2 = 0 (should do nothing)
- 2 rs2 = 32 (should do nothing)
- 2 rs2 = 64 (should do nothing)
- 2 rs2 = 128 (should do nothing)
- 5 rs2[4:0] = 0 but other numbers are random (should still do nothing)
- 2 comparing `0x1F` with `0x3F` (should be the same result)
- 2 comparing `0xF` and `0x1F` to see bit 4 is used
- 2 `0x8000_000X` rs2[4:0] = 4 = `0xF800_0000`
- 2 `0x8000_00XX` rs2[4:0] = 8 = `0xFF80_0000`
- 2 `0x8000_0XXX` rs2[4:0] = 12 = `0xFFF8_0000`
- 2 `0x8000_XXXX` rs2[4:0] = 16 = `0xFFFF_8000`
- 5 rs1 = `0x0000_XXXX` rs2[4:0] >= 16, should clear (X is non zero)
- 5 rs1 = `0x0XXX_X000` rs2[4:0] = 4, should give `0x00XX_XX00` (X is non zero)
- 5 rs1 = `0x0XXX_X000` rs2[4:0] = 8, should give `0x000X_XXX0` (X is non zero)
- 5 rs1 = `0x0XXX_X000` rs2[4:0] = 12, should give `0x0000_XXXX` (X is non zero)
- 5 rs1 = `0x0XXX_X000` rs2[4:0] = 16, should give `0x0000_0XXX` (X is non zero)
- 10 rs1[31] = 1, rs2 = 31, should be `0xFFFF_FFFF`
- 1 rs1 = `0x8000_0000`, rs2 = 31, should be `0xFFFF_FFFF`
- 3 rs1 = `0xFFFF_FFFF`, rs2 = random, should be `0xFFFF_FFFF`

## SLT

- 25 random
- 10 rs1 < rs2 (where bit 31 = 0)
- 10 rs1 < rs2 (where bit 31 = 1)
- 10 rs1 > rs2 (where bit 31 = 0)
- 10 rs1 > rs2 (where bit 31 = 1)
- 10 rs1 = rs2 (where bit 31 = 0)
- 10 rs1 = rs2 (where bit 31 = 1)
- 2 Equal value in different registers where bit 31 = 0 (so 4 cases total)
- 2 Equal value in different registers where bit 31 = 1 (so 4 cases total)
- 2 Rd = rs1
- 2 Rd = rs2
- 2 Rd = rs1 = rs2
- 2 Rd = x0
- 2 rs1 = x0
- 2 rs2 = x0
- 1 rs1 = `0x80000000` < rs2 = `0x80000001` (1)
- 1 rs1 = `0x80000000` < rs2 = `0x7FFFFFFF` (1)
- 1 rs1 = `0x7FFFFFFF` < rs2 = `0x80000000` (0)
- 1 rs1 = `0x00000000` < rs2 = `0x7FFFFFFF` (1)
- 1 rs1 = `0x7FFFFFFF` < rs2 = `0x00000000` (0)

## SLTU

- 25 random
- 10 rs1 < rs2 (where bit 31 = 0, shouldn't make a difference)
- 10 rs1 < rs2 (where bit 31 = 1, shouldn't make a difference)
- 10 rs1 > rs2 (where bit 31 = 0,  shouldn't make a difference)
- 10 rs1 > rs2 (where bit 31 = 1,  shouldn't make a difference)
- 10 rs1 = rs2 (where bit 31 = 0,  shouldn't make a difference)
- 10 rs1 = rs2 (where bit 31 = 1,  shouldn't make a difference)
- 2 Equal value in different registers where bit 31 = 0 (so 4 cases total)
- 2 Equal value in different registers where bit 31 = 1 (so 4 cases total)
- 2 Rd = rs1
- 2 Rd = rs2
- 2 Rd = rs1 = rs2
- 2 Rd = x0
- 2 rs1 = x0
- 2 rs2 = x0
- 1 rs1 = `0x80000000` < rs2 = `0x80000001` (1)
- 1 rs1 = `0x80000000` < rs2 = `0x7FFFFFFF` (0)
- 1 rs1 = `0x7FFFFFFF` < rs2 = `0x80000000` (1)
- 1 rs1 = `0x00000000` < rs2 = `0x7FFFFFFF` (1)
- 1 rs1 = `0x7FFFFFFF` < rs2 = `0x00000000` (0)

## ADDI

- 25 random
- 15 random with imm = `0x8XX`
- 2 rd = x0
- 5 rs1 = x0
- 2 rd = rs1
- 2 imm = 0
- 1 rs1 = `0xFFFFFFFF`, imm = `0x001` (`0x00000000`)
- 1 rs1 = `0x00000000`, imm = `0x800` (`0xFFFFF800`)
- 1 rs1 = `0x00000000` imm = `0x7FF` (`0x000007FF`)
- 1 rs1 = `0x00000000` imm = `0xFFF` (`0xFFFFFFFF`)
- 1 rs1 = `0x7FFFFFFF` imm = `0x001` (`0x80000000`)
- 1 rs1 = `0x80000000` imm = `0xFFF` (`0x7FFFFFFF`)
- 5 rs1 = `0x00000000` imm = `0x8XX` (should sign extend)

## XORI

- 25 random
- 2 rd = x0
- 5 rs1 = x0
- 2 rd = rs1
- 2 imm = 0
- 1 rs1 = `0x00000000` imm = `0xFFF`
- 1 rs1 = `0xFFFFFFFF` imm = `0x000`
- 1 rs1 = `0xFFFFFFFF` imm = `0xFFF`
- 1 rs1 = `0x00000000` imm = `0x00000000`
- 2 imm = `0xFFF` (~rs1)
- 2 imm = `0x7FF` ( rd[31:11] preserved, rd[10:0] flipped )
- 2 imm = `0x800` ( rd[31:11], rd[10:0] )
