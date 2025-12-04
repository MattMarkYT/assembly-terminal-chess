COMMENT !

Procedures:
SetFeedback PROTO
	-- Sets the FEEDBACK variable to the given feedback type

GetFeedback PROTO
	-- Sets al to the value of FEEDBACK

PrintFeedback PROTO
	-- Prints the given feedback type in the FEEDBACK variable then clears the variable, else prints nothing


Macros:
mSetFeedback MACRO type:REQ
    -- Sets the FEEDBACK variable to the given feedback type without changing al

END COMMENT !

SetFeedback PROTO
GetFeedback PROTO
PrintFeedback PROTO

mSetFeedback MACRO type:REQ
    push ax
    mov al, type
    call SetFeedback
	pop ax
ENDM


; Feedback Codes
INVALID_MOVE        EQU 1
MOVE_OUTSIDE_RANGE  EQU 2
KING_LEFT_IN_CHECK  EQU 3
EMPTY_SQUARE_MOVE   EQU 4
MISMATCH_OWNER      EQU 5
MISMATCH_COLOR_CAPT EQU 6
BLOCKED_PATH        EQU 7
ERROR_PATH          EQU 8
ERROR_KING_CAPTURE  EQU 9
SAME_SQUARE         EQU 10
KING_CANT_CASTLE    EQU 11
CASTLE_PATH_BLOCKED EQU 12
