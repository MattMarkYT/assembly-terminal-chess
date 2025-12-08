include Irvine32.inc
include Macros.inc
include ChessIO.inc
include ChessFeedback.inc

INPUT_SIZE EQU 5

.data

    userInput BYTE INPUT_SIZE DUP(0)
    GAME_STATUS BYTE 0

    THREEFOLD_STR   BYTE "The same moves were repeated.",13,10,0
    FIFTY_MOVE_STR  BYTE "No captures or pawn moves in 50 moves.",13,10,0
    INSUF_MAT_STR   BYTE "There aren't enough pieces to checkmate.",13,10,0
    NO_MOVES_STR    BYTE " ran out of moves.",13,10,0
    MUTUAL_STR      BYTE "It was a mutual agreement.",13,10,0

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
    ; Input: ah (GAME_STATUS) Feedback (Stalemate type)
    PrintStalemate PROC
        call GetFeedback

        mWrite "It's a draw! "

        cmp al, THREEFOLD
        je THREEFOLD_F
        cmp al, FIFTY_MOVE
        je FIFTY_MOVE_F
        cmp al, INSUF_MAT
        je INSUF_MAT_F
        cmp al, NO_MOVES
        je NO_MOVES_F
        cmp al, MUTUAL
        je MUTUAL_F

        mWriteln "Unknown Stalemate value error. This is a bug."
        jmp SKIP

        THREEFOLD_F:
            mov edx, OFFSET THREEFOLD_STR
            jmp PRINT_IT
        FIFTY_MOVE_F:
            mov edx, OFFSET FIFTY_MOVE_STR
            jmp PRINT_IT
        INSUF_MAT_F:
            mov edx, OFFSET INSUF_MAT_STR
            jmp PRINT_IT
        NO_MOVES_F:
            test ah, IS_BLACK_TURN
            jz WHITE_NO_MOVES               ; If it's currently white's turn, they ran out of moves

                mWrite "Black"
                jmp BLACK_NO_MOVES

            WHITE_NO_MOVES:
                mWrite "White"
                
            BLACK_NO_MOVES:
            mov edx, OFFSET NO_MOVES_STR
            jmp PRINT_IT
        MUTUAL_F:
            mov edx, OFFSET MUTUAL_STR
            jmp PRINT_IT

        PRINT_IT:
        call WriteString

        SKIP:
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

    OrGameStatus PROC
        or al, GAME_STATUS
        mov GAME_STATUS, al
        ret
    OrGameStatus ENDP

    SwitchTurn PROC
        mov al, GAME_STATUS
        xor al, IS_BLACK_TURN
        mov GAME_STATUS, al
        ret
    SwitchTurn ENDP

END