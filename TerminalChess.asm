; Author: Matthew Marquez
; Terminal Chess written in assembly

include Irvine32.inc
include Macros.inc

include SmallHelpers.inc
include ChessFeedback.inc
include ChessHistory.inc
include Chessboard.inc
include ChessIO.inc

.data

    resign_str BYTE "resi",0
    exit_str BYTE "exit",0
    chess_title BYTE "Terminal Chess",0

    FIFTY_MOVE_RULE BYTE 0

.code

main PROC
    invoke SetConsoleTitle, OFFSET chess_title
    PLAY_AGAIN:
    call chess
    je QUIT_GAME

    INVALID_MENU:
    mwriteln<"Do you want to play again? [y/n]:  ">
    call ReadChar
    call YesOrNo
    jc PLAY_AGAIN   ; if answer was y
    jz QUIT_GAME    ; if answer was n

    ; else input is invalid
    mwriteln <"Invalid Input. Try again!">

    jmp INVALID_MENU

    QUIT_GAME:
    exit

main ENDP

chess PROC
    
    ; Initialize Chessboard
        call initChessboard
    ; Clear Feedback
        mSetFeedback 0
    ; Clear registers
        mov eax, 0
        mov ebx, 0
        mov ecx, 0
        mov edx, 0
        mov esi, 0
        call GetChessboardEdi
        add edi, 64             ; Just so we don't get segmentation fault on first move (due to PrintChessboard)
    ; Reset data
    call SetGameStatus
    mov [FIFTY_MOVE_RULE], 0
    call ResetChessHistory

    jmp StartTurn

    StartTurnError:
    ; If invalid move, we want to load last moved piece
        pop edi                 ; address
        pop ax                  ; then value
        mov [edi], al
    StartTurn:
        call Clrscr             ; Clear Screen

        call GetGameStatusAL
        call PrintChessboard    ; Print Chessboard
        
        call PrintWhoseTurn     ; Print the "Enter your move" label
        call PrintFeedback      ; Print feedback if any

        ;mWrite "Current History Length: "
        ;call GetChessHistoryLength
        ;call WriteDec
        ;call Crlf
    
    GetInput:
        mov al, [edi]           ; Save last moved piece (This is the last light blue piece)
        push ax                 ; value
        push edi                ; then address
        ; Clear Feedback
        mSetFeedback 0
        ; Clear registers
        mov eax, 0
        mov ebx, 0
        mov ecx, 0
        mov edx, 0
        mov esi, 0
        mov edi, 0

        mGotoxy 17,20           ; Move cursor to label "Enter your move: "
        call GetChessInput      ; Ask the player for input

        Invoke CompareInputString, OFFSET exit_str
        je EXIT_L
        Invoke CompareInputString, OFFSET resign_str
        je IS_RESIGN

        call ProcessInput           ; Turns ascii input in userInput into coords ranging from 0-7 in edx
        call GetFeedback
        cmp al, 0
        jne StartTurnError          ; If FEEDBACK != 0, restart turn

    InputValidation:
        ; Pre-move Validation
        call PreMoveValidation      ; Lots of small checks for pre move validation
        call GetFeedback
        push ax
        cmp al, 0
        pop ax
        jne StartTurnError          ; If FEEDBACK != 0, restart turn

        ; In-move Validation
        call InMoveValidation       ; Check if pathing is valid
        call GetFeedback
        push ax
        cmp al, 0
        pop ax
        jne StartTurnError          ; If FEEDBACK != 0, restart turn

        call SetCapturedPiece       ; Set ChessHistory captured move
        call SetMovedPieceBefore    ; Set ChessHistory moved piece before

        ; Post-move Validation
        call PostMoveValidation     ; On a copy, do the move and test if king is in check
        call GetFeedback            ; move FEEDBACK Byte into al
        push ax
        cmp al, 0
        pop ax
        jne StartTurnError          ; If FEEDBACK != 0, restart turn

    mov al, [edi]
    or al, HAS_MOVED
    mov [edi], al
    ; Input is valid
    call PawnPromotion              ; Check if Pawn Promotion is in play

    ; Save History
    call SetMovedPieceAfter
    call SetMoveCoords
    call IncrementChessHistory

    ; Switch turn
    call GetGameStatusAL
    xor al, IS_BLACK_TURN
    call SetGameStatus

    ; Increment 50 move rule
    mov al, FIFTY_MOVE_RULE
    inc al
    mov FIFTY_MOVE_RULE, al

    add esp, 6                  ; We clear last moved piece from stack since current move is valid

    mov al, [edi]
    call CheckmateCondition
    mov [edi], al

    call GetGameStatusAL
    test al, GAMEOVER
    jnz GAME_IS_OVER

    call StalemateCondition

    call GetFeedback
    cmp al, 0
    jne GAME_IS_OVER

    jmp StartTurn               ; Loop back
    

    IS_RESIGN:
    ; Gameover
        add esp, 6              ; Clear last moved piece from stack
        call GetGameStatusAL
        or al, GAMEOVER
        or al, CHECKMATE
        call SetGameStatus
    GAME_IS_OVER:
    call Clrscr                 ; Clear Screen
    call PrintChessboard        ; Print Chessboard

    call GetGameStatusAL

    test al, CHECKMATE
    jnz IS_CHECKMATE

    test al, STALEMATE
    jnz IS_STALEMATE

    jmp UNKNOWN_ERROR

    IS_CHECKMATE:
        call GetGameStatusAL
        call PrintWinner
    ret

    IS_STALEMATE:
        call PrintStalemate
    ret
    UNKNOWN_ERROR:
        mWriteln "Game ended wrongly. This is a bug."
    ret
    EXIT_L:
        add esp, 6              ; Clear last moved piece from stack
        test al, 0              ; Set Zero flag
    ret
chess ENDP

; A series of checks to determine if player has been checkmated
; Input: 
; Output: 
CheckmateCondition PROC uses edi ax
    call GetChessboardEsi
    call GetGameStatusAH
    call MoveDXToKing

    call CanKingMove
    call GetFeedback
    cmp al, 0                   ; No feedback == king can move
    je SKIP                     ; If king can move, not checkmate

    call CheckForSquareAttackers
    cmp cl, 1
    jg IS_CHECKMATE             ; If king can't move and checked by > one piece, it is checkmate
    jl SKIP                     ; If checked by no piece, not checkmate

    ; else if checked by one piece
    call GetChessboardEdi
    call MoveDPointerToSquare
    ror edx, 16                 ; Swap King Coords to destination side (most sig half of edx)
    mov dx, bx                  ; Move Attacking piece coords to source side (least sig half of edx)
    
    call GetChessboardEsi
    call MoveSPointerToSquare
    call GetPieceLogic
    call GetCoordsDifference
    
    cmp bl, LSHAPE
    je SKIP_NORMALIZE
    
    call NormalizeVectors

    SKIP_NORMALIZE:
    call CheckPathForDefenders
    call GetFeedback
    cmp al, 0
    je IS_CHECKMATE

    jmp SKIP

    IS_CHECKMATE:
        call GetGameStatusAL
        or al, GAMEOVER
        or al, CHECKMATE
        call SetGameStatus
    SKIP:
        mSetFeedback 0
    ret
CheckmateCondition ENDP

; Checks if game is in Stalemate
; Output: Feedback (0 if not stalemate, else is stalemate)
StalemateCondition PROC uses edi
    ; Set coords and pointer to start of array
    mov dl, 0
    mov dh, 7
    call GetChessboardEsi

    ; Prepare ah with whose turn it is
    call GetGameStatusAH         ; Get Game Status
    and ah, IS_BLACK_TURN       ; Isolate game status's is_black_turn bit

    ; 1) Check Chess History for Threefold Repetition
    call CheckThreefoldRepetition
    jz IS_STALEMATE                    ; If zero flag set, is stalemate

    ; 2) Search through array, simulate all moves for pieces current player owns
    SEARCH_FOR_P:
        mov al, [esi]               ; Get square info
        cmp al, 0
        je SKIP_PIECE               ; If square == 0 (empty), skip this piece
        and al, IS_BLACK            ; Isolate piece's is_black bit
        xor al, ah                  ; Check if player owns piece
        jnz SKIP_PIECE              ; If different color, skip this piece

        CHECK_MOVES:
        call CanPieceMove
        call GetFeedback
        cmp al, 0
        je FIFTY_RULE               ; If valid move, check more conditions

        SKIP_PIECE:
        inc esi
        inc dl                      ; Look at next column
        cmp dl, 8
        jl SEARCH_FOR_P             ; If column < 8, go back
        mov dl, 0                   ; reset column to 0
        dec dh                      ; Look at next row
        jns SEARCH_FOR_P            ; If row >= 0, go back

    jmp IS_STALEMATE            ; If found no valid moves, is stalemate
    
    ; 3) 50 move rule (UNFINISHED)
    FIFTY_RULE:
        ;mov al, FIFTY_MOVE_RULE
        ;cmp FIFTY_MOVE_RULE, 99
        ;jg IS_STALEMATE

    ; 4) insufficient material (UNIMPLEMENTED)

    jmp SKIP

    IS_STALEMATE:
        mSetFeedback 1
        call GetGameStatusAL
        or al, GAMEOVER
        or al, STALEMATE
        call SetGameStatus

    SKIP:
    ret
StalemateCondition ENDP

; Check if the previous move was a pawn,
; If so, check if it needs to be promoted, then promote
; Input: edi (piece that just moved)
; Output: edi (changes made)
PawnPromotion PROC uses ebx ecx edx
    mov al, [edi]           ; Get previous piece
    mov bl, al              ; Make a copy
    and bl, 0F0h            ; Clear piece type from copy
    and al, 00Fh             ; Isolate piece type
    cmp al, PAWN
    mov al, 0               ; zero out al
    jne SKIP                ; If not a pawn, skip

    ; else continue
    ror edx, 16             ; Switch coords to destination
    cmp dh, 7
    je DO_PROMOTION         ; If y == 7, do promotion
    cmp dh, 0
    jne SKIP                ; If y != 0, skip

    ; else, do promotion
    DO_PROMOTION:
    mWrite "Promote your pawn  (Q, R, N, B): "
    GET_INPUT:
    call ReadChar
    and al, 11011111b

    cmp al, SYM_QUEEN
    je QUEEN_P

    cmp al, SYM_ROOK
    je ROOK_P

    cmp al, SYM_KNIGHT
    je KNIGHT_P

    cmp al, SYM_BISHOP
    je BISHOP_P

    jmp GET_INPUT

    QUEEN_P:
        mov al, QUEEN           ; Set al to QUEEN value
        or bl, al               ; Change piece in ah to the new piece
        jmp END_PROMOTION
    ROOK_P:
        mov al, ROOK            ; Set al to ROOK value
        or bl, al               ; Change piece in ah to the new piece
        jmp END_PROMOTION
    KNIGHT_P:
        mov al, KNIGHT          ; Set al to KNIGHT value
        or bl, al               ; Change piece in ah to the new piece
        jmp END_PROMOTION
    BISHOP_P:
        mov al, BISHOP          ; Set al to BISHOP value
        or bl, al               ; Change piece in ah to the new piece

    END_PROMOTION:
    mov [edi], bl

    SKIP:
    ret
PawnPromotion ENDP

END main
