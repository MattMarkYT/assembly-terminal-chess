include Irvine32.inc
include Macros.inc
include ChessIO.inc
include ChessFeedback.inc
include ChessHistory.inc

INPUT_SIZE EQU 5

.data

    userInput BYTE INPUT_SIZE DUP(0)
    GAME_STATUS BYTE 0

.code 

    ;----------;
    ; 1) Input ;
    ;----------;

    ; Simply gets the input from user and puts it in userInput
    ; Output: userInput (ascii of coords)
    GetChessInput PROC

        mov edx, OFFSET userInput   ; ReadString takes edx as buffer address
        mov ecx, INPUT_SIZE         ; ReadString takes ecx as the input size
        call ReadString

        ret
    GetChessInput ENDP

    ; Gets input from userInput and converts the ascii characters to chessboard coords
    ; Input: userInput (ascii of coords)
    ; Output: edx (y2x2y1x1), Feedback (out of range)
    ProcessInput PROC
        ; Convert characters to decimal values
        ; userInput (a2c4[0123] in memory -> 4c2a[3210] in edx)

        ; Letter
        mov al, [userInput+2]   ; Third char
        sub al, 97
        mov dl, al          ; Move into dl (x)
        ; Number
        mov al, [userInput+3]   ; Fourth char
        sub al, 49
        mov dh, al          ; Move into dh (y)

        ror edx, 16

        ; Letter
        mov al, [userInput]     ; First char
        sub al, 97              
        mov dl, al          ; Move into dl (x)
        ; Number
        mov al, [userInput+1]   ; Second char
        sub al, 49
        mov dh, al          ; Move into dh (y)

        NotSameSquare:
        ; Check if coords are inside range (0-7)
        test edx, 0F8F8F8F8h
        jz SKIP                 ; If in range, SKIP feedback

        mSetFeedback MOVE_OUTSIDE_RANGE
        SKIP:
        ret
    ProcessInput ENDP

    ; Compares input string with userInput
    ; Input: string (to compare with userInput)
    ; Output: Zero flag (set if equal)
    CompareInputString PROC, string:PTR BYTE
        Invoke Str_compare, string, OFFSET userInput
        ret
    CompareInputString ENDP

    ;-------;
    ; 2) UI ;
    ;-------;

    ; Simply prints a label saying whose turn it is
    ; Input: al (GAME_STATUS)
    PrintWhoseTurn PROC
        ;mWrite "Current History Length: "
        ;call GetChessHistoryLength
        ;call WriteDec
        ;call Crlf

        test al, IS_BLACK_TURN
        jnz BLACK_TURN

        mWriteln <"White's turn">
        jmp SKIP

        BLACK_TURN:
        mWriteln <"Black's turn">

        SKIP:
        mWriteln <"------------">
        mWriteln <"Enter your move: ">
        call crlf
        ret
    PrintWhoseTurn ENDP

    ; Prints the winner
    ; Input: al (GAME_STATUS)
    PrintWinner PROC
        test al, IS_BLACK_TURN
        jz BLACK_WON                ; If it's currently white's turn, that means black won

        mWriteln "White Won!"
        jmp SKIP

        BLACK_WON:
        mWriteln "Black Won!"

        SKIP:
        ret
    PrintWinner ENDP

    ; Prints Stalemate
    ; Input: Feedback (Stalemate type)
    PrintStalemate PROC
        ;test al, IS_BLACK_TURN
        ;jz WHITE_NO_MOVES           ; If it's currently white's turn, that means white has no moves

        mWriteln "NO ONE WINS LOSERSSSSS"

        ret
    PrintStalemate ENDP

    ;---------;
    ; 3) Misc ;
    ;---------;
    GetGameStatusAL PROC
        mov al, GAME_STATUS
        ret
    GetGameStatusAL ENDP

    GetGameStatusAH PROC
        mov ah, GAME_STATUS
        ret
    GetGameStatusAH ENDP

    GetGameStatusDL PROC
        mov dl, GAME_STATUS
        ret
    GetGameStatusDL ENDP

    GetGameStatusDH PROC
        mov dh, GAME_STATUS
        ret
    GetGameStatusDH ENDP

    SetGameStatus PROC
        mov GAME_STATUS, al
        ret
    SetGameStatus ENDP

END