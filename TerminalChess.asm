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

    draw_str    BYTE "draw",0
    resign_str  BYTE "resi",0
    exit_str    BYTE "exit",0
    chess_title BYTE "Terminal Chess",0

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

; Prints a cool
; Input: 
CoolMenu PROC

CoolMenu ENDP

;---------------------;
; *** CHESS STUFF *** ;
;---------------------;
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
    call ResetChessHistory

    jmp StartTurn

    MutualDraw:
        call GetGameStatusAL
        test al, DO_OFFER_DRAW
        jnz ACCEPT_DRAW

        mSetFeedback GOING_TO_OFFER_DRAW
        mov al, DO_OFFER_DRAW
        call OrGameStatus
        pop edi                 ; address
        pop ax                  ; then value
        mov [edi], al
        jmp StartTurn

        ACCEPT_DRAW:
            add esp, 6
            mSetFeedback MUTUAL
            mov al, GAMEOVER
            or al, STALEMATE
            call OrGameStatus
            jmp GAME_IS_OVER

    StartTurnError:
    ; If invalid move, we want to load last moved piece
        ; Cancel draw offering
        mov ah, DO_OFFER_DRAW
        not ah
        call GetGameStatusAL
        and al, ah
        call SetGameStatus

        ; Load last moved piece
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

        Invoke CompareInputString, OFFSET draw_str
        je MutualDraw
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
        push ax
        call GetFeedback
        cmp al, 0
        pop ax
        jne StartTurnError          ; If FEEDBACK != 0, restart turn

        ; In-move Validation
        call InMoveValidation       ; Check if pathing is valid
        push ax
        call GetFeedback
        cmp al, 0
        pop ax
        jne StartTurnError          ; If FEEDBACK != 0, restart turn

        call SetCapturedPiece       ; Set ChessHistory captured move
        call SetMovedPieceBefore    ; Set ChessHistory moved piece before

        ; Post-move Validation
        call PostMoveValidation     ; On a copy, do the move and test if king is in check
        push ax
        call GetFeedback            ; move FEEDBACK Byte into al
        cmp al, 0
        pop ax
        jne StartTurnError          ; If FEEDBACK != 0, restart turn

    ; Input is valid
    mov al, [edi]
    or al, HAS_MOVED
    mov [edi], al

    call PawnPromotion              ; Check if Pawn Promotion is in play

    ; Save History
    call SetMovedPieceAfter
    call SetMoveCoords
    call IncrementChessHistory

    ; Switch turn
    call SwitchTurn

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

    ; If player is offering draw, set draw offer feedback
    call GetGameStatusAL
    test al, DO_OFFER_DRAW
    jz NO_OFFER
    mSetFeedback OFFERED_DRAW
    NO_OFFER:

    jmp StartTurn               ; Loop back
    
    IS_RESIGN:
    ; Gameover
        add esp, 6              ; Clear last moved piece from stack
        mov al, GAMEOVER
        or al, CHECKMATE
        call OrGameStatus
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
        mov al, GAMEOVER
        or al, CHECKMATE
        call OrGameStatus
    SKIP:
        mSetFeedback 0
    ret
CheckmateCondition ENDP

; Checks if game is in Stalemate
; Output: Feedback (0 if not stalemate, else is stalemate)
StalemateCondition PROC uses edi
    ; 1) Check Chess History for Threefold Repetition
    call CheckThreefoldRepetition
    mSetFeedback THREEFOLD
    jz IS_STALEMATE                 ; If zero flag set, is stalemate

    ; 2) Check 50 move rule
    call CheckFiftyMoveRule
    mSetFeedback FIFTY_MOVE
    jz IS_STALEMATE                 ; If zero flag set, is stalemate

    ; 3) insufficient material
    call CheckInsufficientMaterial
    mSetFeedback INSUF_MAT
    jz IS_STALEMATE                 ; If zero flag set, is stalemate

    ; 4) Search through array, simulate all moves for pieces current player owns
    call HasValidMoves
    mSetFeedback NO_MOVES
    jnz IS_STALEMATE
    
    mSetFeedback 0
    ; Isn't a stalemate
    jmp SKIP

    IS_STALEMATE:
        mov al, GAMEOVER
        or al, STALEMATE
        call OrGameStatus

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
