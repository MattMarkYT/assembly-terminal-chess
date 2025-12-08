COMMENT !

Procedures:
GetChessInput PROTO

ProcessInput PROTO

CompareInputString PROTO, string:PTR BYTE
    -- Compares input string with userInput
    -- Input: string (to compare with userInput)
    -- Output: Zero flag (set if equal)

PrintWhoseTurn PROTO

PrintWinner PROTO

PrintStalemate PROTO

GetGameStatusAL PROTO

GetGameStatusAH PROTO

GetGameStatusDL PROTO

GetGameStatusDH PROTO

SetGameStatus PROTO

OrGameStatus PROTO

SwitchTurn PROTO

END COMMENT !

GetChessInput PROTO
ProcessInput PROTO
CompareInputString PROTO, string:PTR BYTE
PrintWhoseTurn PROTO
PrintWinner PROTO
PrintStalemate PROTO
GetGameStatusAL PROTO
GetGameStatusAH PROTO
GetGameStatusDL PROTO
GetGameStatusDH PROTO
SetGameStatus PROTO
OrGameStatus PROTO
SwitchTurn PROTO

; Game Status Flags
GAMEOVER        EQU 00000001b
STALEMATE       EQU 00000010b
CHECKMATE       EQU 00000100b
DO_OFFER_DRAW   EQU 00001000b
IS_BLACK_TURN   EQU 10000000b

; Stalemate Types
THREEFOLD       EQU 1
FIFTY_MOVE      EQU 2
INSUF_MAT       EQU 3
NO_MOVES        EQU 4
MUTUAL          EQU 5