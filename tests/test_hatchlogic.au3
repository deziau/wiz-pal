#include "Assert.au3"
#include "..\src\HatchLogic.au3"

_Assert(_HL_Pct(_HL_LeftChance(7, 7, False)) = 50, "equal WF is 50%")
_Assert(_HL_Pct(_HL_LeftChance(1, 10, False)) = 91, "1 vs 10 left 91%")
_Assert(_HL_Pct(1 - _HL_LeftChance(1, 10, False)) = 9, "1 vs 10 right 9%")
_Assert(_HL_LeftChance(4, 8, True) = 1, "right exclusive gives left 1")
_Assert(_HL_Pct(_HL_LeftChance(9, 10, False)) = 67, "Rain Gnome vs Frontier Dragon 67%")
_Assert(_HL_LeftChance(11, 5, False) = -1, "WF above 10 rejected")
_Assert(_HL_LeftChance("x", 5, False) = -1, "non-numeric WF rejected")
_Assert(_HL_HatchesFor(0.1, 0.5) = 7, "hatches 50%")
_Assert(_HL_HatchesFor(0.1, 0.75) = 14, "hatches 75%")
_Assert(_HL_HatchesFor(0.1, 0.9) = 22, "hatches 90%")
_Assert(_HL_HatchesFor(0.1, 0.99) = 44, "hatches 99%")
_Assert(_HL_HatchesFor(0, 0.9) = -1, "p 0 never")
_Assert(_HL_HatchesFor(1, 0.9) = 1, "p 1 once")
_Assert(Abs(_HL_AtLeastOnce(0.1, 7) - 0.5217) < 0.001, "at least once")
_Assert(_HL_Sentence(0.1) = "Half the time by hatch 7, 9 in 10 by hatch 22.", "sentence")
_AssertDone()
