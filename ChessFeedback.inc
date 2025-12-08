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


; Error Feedback Codes
INVALID_MOVE            EQU 01h
MOVE_OUTSIDE_RANGE      EQU 02h
KING_LEFT_IN_CHECK      EQU 03h
EMPTY_SQUARE_MOVE       EQU 04h
MISMATCH_OWNER          EQU 05h
MISMATCH_COLOR_CAPT     EQU 06h
BLOCKED_PATH            EQU 07h
ERROR_PATH              EQU 08h
ERROR_KING_CAPTURE      EQU 09h
SAME_SQUARE             EQU 0Ah
KING_CANT_CASTLE        EQU 0Bh
CASTLE_PATH_BLOCKED     EQU 0Ch

; Info Feedback Codes
GOING_TO_OFFER_DRAW     EQU 81h
OFFERED_DRAW            EQU 82h