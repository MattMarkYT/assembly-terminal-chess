include Irvine32.inc
include Macros.inc
include Chessboard.inc
include ChessHistory.inc
include ChessFeedback.inc
include SmallHelpers.inc
include ChessIO.inc

.data

	CHESSBOARD          BYTE 64 DUP (0)
    CHESSBOARD_COPY     BYTE 64 DUP (0)

    ; 4 left bits hold max number of jumps, 4 right bits hold move abilities (diagonal, parallel, etc)
    KING_MOVE BYTE      00010011b   ; 1 max jump    diagonal, parallel
    QUEEN_MOVE BYTE     10000011b   ; 8 max jumps   diagonal, parallel
    KNIGHT_MOVE BYTE    00010100b   ; 1 max jump    L shape
    BISHOP_MOVE BYTE    10000001b   ; 8 max jumps   diagonal
    ROOK_MOVE BYTE      10000010b   ; 8 max jumps   parallel
    PAWN_MOVE BYTE      00101000b   ; 2 max jumps   forward only

.code

;*  Sections  *;

;-------------------;
; 1) Initialization ;
;-------------------;
InitChessboard PROC
    ; Clear board
    mov cl, 64
    mov esi, OFFSET [CHESSBOARD]

    PlaceBlanks:
    mov BYTE PTR [esi], 0
    inc esi
    dec cl
    jnz PlaceBlanks

    ; BLACK
    mov [CHESSBOARD+0], BLACK_ROOK
    mov [CHESSBOARD+1], BLACK_KNIGHT
    mov [CHESSBOARD+2], BLACK_BISHOP
    mov [CHESSBOARD+3], BLACK_QUEEN
    mov [CHESSBOARD+4], BLACK_KING
    mov [CHESSBOARD+5], BLACK_BISHOP
    mov [CHESSBOARD+6], BLACK_KNIGHT
    mov [CHESSBOARD+7], BLACK_ROOK

    mov cl, 8
    mov esi, OFFSET [CHESSBOARD+8]

    PlaceBlackPawns:
    mov BYTE PTR [esi], BLACK_PAWN
    inc esi
    dec cl
    jnz PlaceBlackPawns

    ; WHITE
    mov [CHESSBOARD+56], ROOK
    mov [CHESSBOARD+57], KNIGHT
    mov [CHESSBOARD+58], BISHOP
    mov [CHESSBOARD+59], QUEEN
    mov [CHESSBOARD+60], KING
    mov [CHESSBOARD+61], BISHOP
    mov [CHESSBOARD+62], KNIGHT
    mov [CHESSBOARD+63], ROOK

    mov cl, 8
    mov esi, OFFSET [CHESSBOARD+48]

    PlaceWhitePawns:
    mov BYTE PTR [esi], PAWN
    inc esi
    dec cl
    jnz PlaceWhitePawns

    ret
InitChessboard ENDP

;---------------------;
; 2) Input Validation ;
;---------------------;

; A series of premove validations
; Input: edx (Position in this order: y2x2y1x1)
; Output: Feedback (0 if valid move, else if invalid), esi (source square), edi (destination square)
PreMoveValidation PROC uses edx ecx ebx eax
    mSetFeedback 0

    ; Check if source and destination coords are the same
    mov bx, dx                      ; Copy source coords to bx
    ror edx, 16                     ; Temp switch dx to the destination coords
    cmp bx, dx
    ror edx, 16
    jne NOT_SAME_SQUARE             ; if source != destination, continue

        mSetFeedback SAME_SQUARE        ; else set feedback and skip to the end
        jmp SKIP

    NOT_SAME_SQUARE:
    ; Getting the source square
    call GetChessboardEsi
    call MoveSPointerToSquare       ; Move esi to coords in dx

    ; Remove IS_EN_PASSANTABLE (Pawns can only be en passanted the move after, so we're removing the attribute)
    mov bl, [esi]
    and bl, NO_EN_PASSANT
    mov BYTE PTR [esi], bl
    
    ; Check if square is empty
    mov al, [esi]
    cmp al, 0
    jne SQUARE_NOT_EMPTY

        mSetFeedback EMPTY_SQUARE_MOVE
        jmp SKIP

    SQUARE_NOT_EMPTY:
    ; Check if player owns the moving piece
    mov al, [esi]               ; Get square info
    call GetGameStatusAH        ; Get Game Status to ah

    and al, IS_BLACK            ; Isolate piece's is_black bit
    and ah, IS_BLACK_TURN       ; Isolate game status's is_black_turn bit
    xor al, ah                  ; Check if the color is the same
    jz SOURCE_CORRECT_COLOR     ; If same, continue

        mSetFeedback MISMATCH_OWNER
        jmp SKIP

    SOURCE_CORRECT_COLOR:
    ; Getting the destination square
    ror edx, 16                 ; Switch dx to the destination square
    call GetChessboardEdi
    call MoveDPointerToSquare   ; Move edi to coords in dx
    ror edx, 16                 ; Switch dx back to source square
    ; Check if there is a piece there
    mov al, [edi]               ; Get destination square info
    cmp al, 0
    jne CHECK_COLOR             ; If al != 0 (not empty), check color

    jmp SKIP                    ; else don't check color

    CHECK_COLOR:
    ; Check if captured piece is the same color
    ; (Note: ah already has game status's color bit from earlier)
    mov al, [edi]                   ; Get destination square info
    and al, IS_BLACK                ; Isolate is_black bit
    xor al, ah                      ; Check if the color is the same
    jnz SKIP                        ; If different, continue

    ; Else check if castle
    mov al, [esi]                   ; Get source
    and al, 0Fh
    cmp al, KING
    jne NOT_CASTLE                  ; If not king, set feedback
    mov al, [edi]                   ; Get destination
    and al, 0Fh
    cmp al, ROOK
    je SKIP                         ; If not rook, set feedback                 

    NOT_CASTLE:
    mSetFeedback MISMATCH_COLOR_CAPT

    SKIP:
    ret
PreMoveValidation ENDP

; Checks if the given coords match a move type (parallel, diagonal, etc),
; Then checks if path is valid
; Input: edx (Position in this order: y2x2y1x1), esi (source square), edi (destination square)
; Output:   Feedback (0 if valid move, else if invalid), edi (moved to captured piece if en passant)
InMoveValidation PROC uses eax ebx ecx edx
    ; Check piece type
    call GetPieceLogic
    call GetFeedback    
    cmp al, 0

    jne SKIP

    call GetCoordsDifference    ; Get difference in coords in edx. al(x) and ah(y) are normal, cl(x) and ch(y) are absolute value
    
    ; Check all of the piece's move abilities to see if it's a valid move
    test bl, DIAGONAL
    jnz DIAGONAL_LOGIC
    DIAGONAL_RET:

    test bl, PARALLEL
    jnz PARALLEL_LOGIC
    PARALLEL_RET:

    test bl, LSHAPE
    jnz LSHAPE_LOGIC
    LSHAPE_RET:

    test bl, FORWARD_ONLY
    jnz FORWARD_ONLY_LOGIC
    FORWARD_ONLY_RET:

    ; If none found, invalid move
    mSetFeedback INVALID_MOVE
    jmp SKIP


    ;   DIAGONAL LOGIC   ;
    ; To check if it's diagonal, we want to know if abs(x) == abs(y)
    DIAGONAL_LOGIC:

    cmp cl, ch
    jne DIAGONAL_RET        ; If move is not diagonal, go back and check other move types

    call NormalizeVectors   ; normalize ax vectors (make them either 1 or -1)
    call CheckPath          ; Check path
    jmp SKIP
    

    ;   PARALLEL LOGIC   ;
    ; To check if it's parallel, we want to know if either x or y is 0 and the other is non 0
    ; I'm just gonna check if cx greater than 7, if not, swap cl and ch and check again
    ; EX: 05 00h > 7 so rotate bits, now 00 05h <= 7
    PARALLEL_LOGIC:

    cmp cx, 7
    jg FLIP                 ; If cx > 7, go rotate bits
    
    jmp IS_PARALLEL

    FLIP:
    ror cx, 8               ; rotate bits
    cmp cx, 7
    ror cx, 8               ; undo in case of jump
    jg PARALLEL_RET         ; If c > 7, go back and check other move types
    
    ror cx, 8               ; redo so non 0 is in cl (CheckPath needs this)
    IS_PARALLEL:
    call NormalizeVectors   ; normalize ax vectors
    call CheckPath          ; Check path
    jmp SKIP


    ;   LSHAPE LOGIC   ;
    ; To check if it's L-shaped, we want to know if x and y have a 2:1 ratio
    ; To-Do: Make this work with moves that are greater than 0201h (Ex: 0402h)
    LSHAPE_LOGIC:
    ; I'm doing a similar trick to parallel
    cmp cx, 0201h
    jne FLIP2           ; If cx doesn't have 2:1 ratio, go rotate bits
    
    jmp IS_LSHAPE

    FLIP2:
    ror cx, 8           ; rotate bits
    cmp cx, 0201h
    ror cx, 8           ; undo in case of jump
    jne LSHAPE_RET      ; If cx != 0201h, go back and check other move types
    
    ror cx, 8           ; redo so lesser value is in cl (CheckPath needs this)
    IS_LSHAPE:

    call CheckPath      ; Check path
    jmp SKIP


    ;   FORWARD ONLY LOGIC   ;
    ; To check if it's Forward Only, we want to know if y changes, but x is 0
    FORWARD_ONLY_LOGIC:
    ; Check double jump
    cmp ch, 1
    jg CHECK_DOUBLE             ; If double jump (y > 1), check double jump

    ; else check if capture
    cmp cx, 0100h
    je CHECK_DIRECTION          ; If change in y == 1 AND change in y == 0, continue
    cmp cx, 0101h
    jne FORWARD_ONLY_RET        ; If change in y != 1 OR change in y != 1, go back and give feedback

    ; else check if valid capture
    mov dl, [edi]
    cmp dl, 0     
    jne CHECK_DIRECTION         ; If square not empty, continue (Normal capture)

    mov edi, esi                ; Move edi to esi
    movsx edx, al               
    neg edx
    add edi, edx                ; add change in x to edi (En passant checks for piece next to pawn)

    mov dl, [edi]
    test dl, IS_EN_PASSANTABLE
    jz FORWARD_ONLY_RET         ; If piece next to pawn can't be en passanted, go back and give feedback

    mov dl, [edi]               ; Get square info
    call GetGameStatusDH        ; Get Game Status
    and dl, IS_BLACK            ; Isolate piece's is_black bit
    and dh, IS_BLACK_TURN       ; Isolate game status's is_black_turn bit
    xor dl, dh                  ; Check if the color is different
    jnz CHECK_DIRECTION         ; If color is different, continue
    
    jmp FORWARD_ONLY_RET        ; else go back and give feedback

    CHECK_DOUBLE:
    cmp cx, 0200h
    jne FORWARD_ONLY_RET        ; If change in y != 2 OR change in x != 0, go back and give feedback
    mov dl, [esi]
    test dl, HAS_MOVED
    jnz FORWARD_ONLY_RET        ; If has moved already, go back and give feedback

    CHECK_DIRECTION:
    mov dh, ah                  ; move change in y into dh
    call GetGameStatusDL
    xor dh, dl                  ; bit is 0 when correct direction
    test dh, IS_BLACK_TURN
    jnz FORWARD_ONLY_RET        ; If incorrect direction, go back and give feedback

    ; Final check, if move isn't diagonal and there's a piece ahead, don't capture
    cmp cl, 0
    jne F_ONLY_CONTINUE         ; If horizontal movement not 0, continue

    ; else check destination
    mov dl, [edi]
    cmp dl, 0
    jne FORWARD_ONLY_RET        ; If square not empty, go back and give feedback
    
    F_ONLY_CONTINUE:
    mov cl, ch                  ; CheckPath uses cl as the loop condition, so put the forward jump distance into it

    ; normalize vectors
    call NormalizeVectors
    call CheckPath

    SKIP:
    ret
InMoveValidation ENDP

; Checks the path between source and destination to see if it's valid
; (For castling, checks if king or rook has moved and if the path between is empty)
; Input: esi starting position, edi ending position, ah y jump direction, al x jump direction, 
;        cl number of jumps, bh max number of jumps for piece type
CheckPath PROC uses esi eax bx cx edx
    ; Since visually rows are in inverse position than they are in the array,
    ; we flip the y jump direction
    neg ah

    sal ah, 3           ; multiply row by 2^3 = 8
    cmp cl, bh
    jle LOOP_START      ; If # of jumps <= to max, valid move
    
    ; else skip check if castle
    ; Note: You may be confused why I'm doing it like this.
    ; If I want to allow custom boards, I want to follow fischer random castle,
    ; which also can be valid for checking a vanilla castle
        mov bl, [esi]       ; Get source
        and bl, 4Fh         ; 4 because that bit is HAS_MOVED bit
        cmp bl, KING
        jne NOT_CASTLE      ; If not king or has moved, not castle

        mov bl, [edi]       ; Get destination
        and bl, 4Fh
        cmp bl, ROOK
        jne NOT_CASTLE      ; If not rook or has moved, not castle

        cmp ah, 0
        jne NOT_CASTLE      ; If change in y not 0, not castle

    jmp LOOP_START      ; Else verify path from king to rook is empty

    NOT_CASTLE:
    mSetFeedback INVALID_MOVE
    jmp SKIP

    LOOP_START:
    ; Searching through path
    movsx edx, ah
    add esi, edx                ; Move over row
    movsx edx, al
    add esi, edx                ; Move over column

    mov dl, [esi]               ; Get next square in path

    dec cl
    jz AFTER_LOOP               ; If we have no more jumps, go to end of loop (We don't include the captured piece)

    cmp dl, 0
    jz LOOP_START               ; If square empty, continue loop

    mSetFeedback BLOCKED_PATH   ; else set feedback and go back
    jmp SKIP

    AFTER_LOOP:

    cmp esi, edi    
    je KING_CHECK               ; If source and destination are equal, continue

    mov dl, [edi]               ; Else check en passant
    test dl, IS_EN_PASSANTABLE
    jnz SKIP                        ; If en passantable, skip king check (king will never be en passantable)

    mSetFeedback ERROR_PATH         ; else set feedback
    jmp SKIP

    ; Check if king is trying to be captured
    KING_CHECK:
    mov al, [edi]                       ; Get square info
    and al, 0Fh                         ; Isolate piece type
    cmp al, KING
    jne SKIP                            ; If not trying to capture king, continue

    mSetFeedback ERROR_KING_CAPTURE     ; Else give feedback

    SKIP:
    ret
CheckPath ENDP

; Confirms that the move is valid by testing it on a copy of the chessboard
; Input: esi (starting square), edi (ending square), edx (move coords)
PostMoveValidation PROC uses eax ecx ebx edx
    ; Make a copy of the chessboard
    call CopyChessboard

    call SetCapturedPiece
  
    ; Mark the piece as en passant if it's a pawn and a double square jump
    ; Check if pawn
    mov bl, [esi]           ; Get piece
    and bl, 0Fh             ; Isolate type
    cmp bl, PAWN
    je IS_PAWN              ; If a pawn, go to IS_PAWN
    cmp bl, KING
    je IS_KING              ; If a pawn, go to IS_KING

    jmp DO_NORMAL_MOVE

    ; * PAWN MOVE * ;
    IS_PAWN:
        cmp cl, 2               ; (abs(y1 - y2) == 2)
        jne CHECK_EN_PASSANT    ; if not double jump, Check if en_passant
        
        ; else set is_en_passantable flag
        mov al, [esi]
        or al, IS_EN_PASSANTABLE
        mov BYTE PTR [esi], al
        jmp DO_NORMAL_MOVE

        CHECK_EN_PASSANT:
            mov bl, [edi]               ; Get destination square
            test bl, IS_EN_PASSANTABLE
            jz DO_NORMAL_MOVE           ; If not en passantable, do normal move

            call EnPassantMove
        jmp START_KING_CHECK            ; Check if king left in check

    ; * CASTLE MOVE * ;
    IS_KING:
        ; Check if castling with rook
        mov bl, [esi]
        and bl, 80h
        or bl, ROOK
        cmp bl, [edi]
        jne DO_NORMAL_MOVE

        call CastleMove
        call GetFeedback
        cmp al, 0
        je SKIP            ; Castle move already checks if king is left in check
        jmp NAHHHH

    ; * NORMAL MOVE * ;
    DO_NORMAL_MOVE:
    call NormalMove

    START_KING_CHECK:
    ; Set up call
    call GetChessboardEsi       ; Start of chessboard
    call GetGameStatusAH        ; Get game status
    
    call MoveDXToKing
    
    mov al, [edi]               ; Save moved piece (fixes en passant issue)
    call CheckForSquareAttacker
    mov [edi], al               ; Restore moved piece
    call GetFeedback
    cmp al, 0
    je SKIP                     ; If no attacker, continue
    
    NAHHHH:
    ; UNDO CHANGE
    call UndoCopyChessboard
    mSetFeedback KING_LEFT_IN_CHECK

    SKIP:
    ret
PostMoveValidation ENDP

; Input: esi (moving piece), edi (captured piece)
NormalMove PROC
    mov al, [esi]
    mov BYTE PTR [edi], al      ; Overwrite destination with moving piece
    mov BYTE PTR [esi], 0       ; Cover up tracks

    ret
NormalMove ENDP

; Input: ah (change in y), al (change in x)
EnPassantMove PROC

    call SetCaptureEnPassant

    shl ah, 3                   ; change in y * 2^3
    add al, ah                  ; change in y * 2^3 + change in x
    movsx eax, al

    mov bl, [esi]               ; Copy source square  
    mov [esi], BYTE PTR 0       ; Clear out source
    mov [edi], BYTE PTR 0       ; Clear out captured piece
    mov [esi+eax], bl           ; Move piece to destination

    ret
EnPassantMove ENDP

; TODO - fix castling in opposite direction
; Input: dx (starting position), al (x jump direction) 
CastleMove PROC uses ax bx cx dx esi
    call GetCoordsDifference
    call NormalizeVectors

    ; We have to check the path to see if king would be attacked
    ; First, we'll check the path from king position to castle position
    mov cl, dl              ; cl = x1 (king)

    cmp al, 0
    jl IS_NEGATIVE          ; If x jump direction is negative

    mov bl, POS_CASTLE
    sub cl, bl              ; x1 -= 6 (king position when castling towards positive x)
    jl UNOVERFLOW           ; x1 < 0
    neg al                  ; If (x1-x2) doesn't overflow, that means we need to switch jump direction
    jmp SKIP_UNOVERFLOW

    IS_NEGATIVE:
    mov bl, NEG_CASTLE
    sub cl, bl              ; x1 -= 2 (king position when castling towards negative x)
    jl UNOVERFLOW
    jmp SKIP_UNOVERFLOW

    UNOVERFLOW:
    neg cl                  ; abs(x1)

    SKIP_UNOVERFLOW:
    inc cl                  ; cl = abs(x1-x2) + 1 
    ; (extra jump because CheckPathForAttackers doesn't include the final square)
    ; This checks if an square in path is attacked
    call CheckPathForAttackers
    mov bh, al
    call GetFeedback
    cmp al, 0
    mov al, bh
    je KING_NOT_ATTACKED    ; if king's path not attacked (feedback == 0), continue

    mSetFeedback KING_CANT_CASTLE
    jmp SKIP

    KING_NOT_ATTACKED:
    ; Check if the path is blocked
    mov bh, 8
    call CheckPath
    mov bh, al
    call GetFeedback
    cmp al, BLOCKED_PATH
    mov al, bh
    jne KING_CAN_MOVE                   ; If the path isn't blocked, continue

    mSetFeedback CASTLE_PATH_BLOCKED    ; Else feedback
    jmp SKIP

    KING_CAN_MOVE:
    mSetFeedback 0
    ; Starting moving pieces
    push edi                ; Save Rook address
    mov dl, bl
    call GetChessboardEdi
    call MoveDPointerToSquare

    mov dl, [esi]
    mov [edi], dl
    mov [esi], BYTE PTR 0

    
    movsx ebx, al
    sub edi, ebx
    mov dl, [edi]

    test dl, 0
    je ROOK_CAN_MOVE

    mSetFeedback CASTLE_PATH_BLOCKED
    jmp SKIP

    ROOK_CAN_MOVE:
    pop esi                 ; Load Rook address
    mov dl, [esi]
    mov [edi], dl
    mov [esi], BYTE PTR 0

    add edi, ebx            ; Put edi back on king (For piece highlighting)

    SKIP:
    ret
CastleMove ENDP

;------------;
; 3) Helpers ;
;------------;

; Output: esi (start address of Chessboard)
GetChessboardEsi PROC
    mov esi, OFFSET CHESSBOARD
    ret
GetChessboardEsi ENDP

; Output: edi (start address of Chessboard) 
GetChessboardEdi PROC
    mov edi, OFFSET CHESSBOARD
    ret
GetChessboardEdi ENDP

; Input: esi (square to copy data from)
; Output: bl (Move Abilities), bh max # of jumps, FEEDBACK (EMPTY_SQUARE_MOVE)
GetPieceLogic PROC
    mov al, [esi]           ; Get square info
    and al, 0Fh             ; Isolate piece type
    cmp al, PAWN
    je PAWN_LOGIC
    cmp al, QUEEN
    je QUEEN_LOGIC
    cmp al, KNIGHT
    je KNIGHT_LOGIC
    cmp al, BISHOP
    je BISHOP_LOGIC
    cmp al, ROOK
    je ROOK_LOGIC
    cmp al, KING
    je KING_LOGIC

    ; If piece not identified, assume square is empty
    mSetFeedback EMPTY_SQUARE_MOVE
    jmp AFTER_COPY_LOGIC
    
    ; This copies the movement logic of the piece type to bx.
    PAWN_LOGIC:
    mov bl, PAWN_MOVE       ; Copy PAWN_MOVE
    and bl, 0Fh             ; Isolate move abilities
    mov bh, PAWN_MOVE       ; Copy PAWN_MOVE
    shr bh, 4               ; Isolate max # of jumps
    jmp AFTER_COPY_LOGIC
    QUEEN_LOGIC:
    mov bl, QUEEN_MOVE
    and bl, 0Fh
    mov bh, QUEEN_MOVE
    shr bh, 4
    jmp AFTER_COPY_LOGIC
    KNIGHT_LOGIC:
    mov bl, KNIGHT_MOVE
    and bl, 0Fh
    mov bh, KNIGHT_MOVE
    shr bh, 4
    jmp AFTER_COPY_LOGIC
    BISHOP_LOGIC:
    mov bl, BISHOP_MOVE
    and bl, 0Fh
    mov bh, BISHOP_MOVE
    shr bh, 4
    jmp AFTER_COPY_LOGIC
    ROOK_LOGIC:
    mov bl, ROOK_MOVE
    and bl, 0Fh
    mov bh, ROOK_MOVE
    shr bh, 4
    jmp AFTER_COPY_LOGIC
    KING_LOGIC:
    mov bl, KING_MOVE
    and bl, 0Fh
    mov bh, KING_MOVE
    shr bh, 4
    
    AFTER_COPY_LOGIC:
    ret
GetPieceLogic ENDP

CopyChessboard PROC uses esi edi cx
    mov esi, OFFSET CHESSBOARD
    mov edi, OFFSET CHESSBOARD_COPY

    mov cl, 64
    COPY:

        mov ch, [esi]
        mov BYTE PTR [edi], ch

        inc esi
        inc edi
        dec cl

    jnz COPY
    ret
CopyChessboard ENDP

UndoCopyChessboard PROC uses esi edi
    mov esi, OFFSET CHESSBOARD
    mov edi, OFFSET CHESSBOARD_COPY

    mov cl, 64
    COPY:

        mov ch, [edi]
        mov BYTE PTR [esi], ch

        inc esi
        inc edi
        dec cl

    jnz COPY
    ret
UndoCopyChessboard ENDP

;-------------;
; 4) Checkers ;
;-------------;

HAS_A_KNIGHT            EQU 10000000b
HAS_A_BISHOP            EQU 01000000b
HAS_A_BISHOP_WHITE      EQU 00100000b
HAS_A_BISHOP_BLACK      EQU 00010000b

; Checks if players have insufficient material stalemate
; Output: Zero flag (1 if stalemate, 0 if not stalemate)
CheckInsufficientMaterial PROC uses ax bx cx dx esi

    ; bl = # of white pieces, bh = flags of which pieces white has
    ; dl = # of black pieces, dh = flags of which pieces black has

    call GetChessboardEsi   ; Set esi to beginning of board
    mov cl, 64              ; 64 squares on the board
    mov dx, 0
    mov bx, 0
    
    ; *** COUNT THE BOARD *** ;
    START_CHECK:
        mov al, [esi]
        cmp al, 0               ; If square is empty, skip it
        je SKIP_PIECE

        test al, IS_BLACK
        jnz PIECE_IS_BLACK      ; If IS_BLACK bit set, piece is black

        ; *** PIECE IS WHITE *** ;
        inc bl
        cmp bl, 2
        jg SKIP     ; If # of pieces > 2, not stalemate

        and al, 0Fh             ; Isolate piece type
        cmp al, BISHOP
        jne NOT_WHITE_BISHOP    ; If not a bishop, check other types

            or bh, HAS_A_BISHOP
            test cl, 1000b
            jnz ODD_ROW
                test cl, 1
                je IS_BLACK_BISHOP
                jmp IS_WHITE_BISHOP

                ODD_ROW:
                test cl, 1
                je IS_WHITE_BISHOP
                jmp IS_BLACK_BISHOP

            IS_WHITE_BISHOP:
            or bh, HAS_A_BISHOP_WHITE   ; Bishop is on a white square
            jmp SKIP_PIECE

            IS_BLACK_BISHOP:
            or bh, HAS_A_BISHOP_BLACK   ; Bishop is on a black square
            jmp SKIP_PIECE

        NOT_WHITE_BISHOP:
        cmp al, KNIGHT
        jne SKIP_PIECE          ; If not a knight, check next piece

        or bh, HAS_A_KNIGHT
        jmp SKIP_PIECE

        PIECE_IS_BLACK:
        ; *** PIECE IS BLACK *** ;
        inc dl
        cmp dl, 2
        jg SKIP     ; If # of pieces > 2, not stalemate

        and al, 0Fh             ; Isolate piece type
        cmp al, BISHOP
        jne NOT_WHITE_BISHOP2   ; If not a bishop, check other types

            or dh, HAS_A_BISHOP
            test cl, 1
            jnz IS_ODD2         ; If counter is odd, black square

            or dh, HAS_A_BISHOP_WHITE   ; Bishop is on a white square
            jmp SKIP_PIECE

            IS_ODD2:
            or dh, HAS_A_BISHOP_BLACK   ; Bishop is on a black square
            jmp SKIP_PIECE

        NOT_WHITE_BISHOP2:
        cmp al, KNIGHT
        jne SKIP_PIECE          ; If not a knight, check next piece

        or dh, HAS_A_KNIGHT
        jmp SKIP_PIECE

        SKIP_PIECE:
        inc esi
        dec cl
    jnz START_CHECK

    ; *** MATERIAL CHECK *** ;
    ; We're going to use the # of pieces and if they're bishops and knights to determine if stalemate

    ; If either one has 1 piece, go to TWO_VS_ONE
    cmp bl, 1
    je TWO_VS_ONE
    cmp dl, 1
    je TWO_VS_ONE

    TWO_VS_TWO:
    ; If both players have same color bishops, is stalemate
    xor bh, dh
    jz IS_MAT_STALEMATE

    jmp SKIP    ; Else not stalemate

    TWO_VS_ONE:
    ; If both players only have kings (1 vs 1), is stalemate
        cmp bl, dl
        je IS_MAT_STALEMATE

    ; If the 2 piece player has a knight, is stalemate
        test bh, HAS_A_KNIGHT
        jnz IS_MAT_STALEMATE
        test dh, HAS_A_KNIGHT
        jnz IS_MAT_STALEMATE

    ; If the 2 piece player has a bishop, is stalemate
        test bh, HAS_A_BISHOP
        jnz IS_MAT_STALEMATE
        test dh, HAS_A_BISHOP
        jnz IS_MAT_STALEMATE

    ; Else is not stalemate
    jmp SKIP

    IS_MAT_STALEMATE:
    test al, 0
    ret
    SKIP:
    or al, 1
    ret
CheckInsufficientMaterial ENDP

; Checks if current player has any moves left
; Output: Zero flag (1 if true, 0 if false)
HasValidMoves PROC
    ; Set coords and pointer to start of array
    mov dl, 0
    mov dh, 7
    call GetChessboardEsi

    ; Prepare ah with whose turn it is
    call GetGameStatusAH         ; Get Game Status
    and ah, IS_BLACK_TURN       ; Isolate game status's is_black_turn bit

    ; Search through array, simulate all moves for pieces current player owns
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
        je SKIP                     ; If valid move, check more conditions

        SKIP_PIECE:
        inc esi
        inc dl                      ; Look at next column
        cmp dl, 8
        jl SEARCH_FOR_P             ; If column < 8, go back
        mov dl, 0                   ; reset column to 0
        dec dh                      ; Look at next row
        jns SEARCH_FOR_P            ; If row >= 0, go back

    SKIP:
    ret
HasValidMoves ENDP

; Input: esi (moving piece), dx (piece coordinates)
; Output: Feedback (0 for valid move, else for invalid)
CanPieceMove PROC uses edi ax
    call GetPieceLogic
    ; Check all of the piece's move abilities to check for valid moves
    test bl, DIAGONAL
    jz NOT_DIAGONAL
        mov ch, 4
        mov eax, 0FFFF0101h ; x1y1 then x1y-1 then x-1y-1 then x-1y1
        call SimulateMoves
        call GetFeedback
        cmp al, 0
        je SKIP
    NOT_DIAGONAL:

    test bl, PARALLEL
    jz NOT_PARALLEL
        mov ch, 4
        mov eax, 00FF0001h  ; x1y0 then x0y-1 then x-1y0 then x0y1
        call SimulateMoves
        call GetFeedback
        cmp al, 0
        je SKIP
    NOT_PARALLEL:

    test bl, LSHAPE
    jz NOT_LSHAPE
        ; First 4 moves 
        mov ch, 4
        mov eax, 0FE010201h ; x1y2 then x2y1 then x1y-2 then x-2y1
        call SimulateMoves
        call GetFeedback
        cmp al, 0
        je SKIP
        ; Last 4 moves
        mov ch, 4
        mov eax, 0FEFF02FFh ; x-1y2 then x2y-1 then x-1y-2 then x-2y-1
        call SimulateMoves
        call GetFeedback
        cmp al, 0
        je SKIP
    NOT_LSHAPE:

    test bl, FORWARD_ONLY
    jz NOT_FORWARD_ONLY
        ; First 2 moves
        mov ch, 2
        mov eax, 010100h    ; x0y1 then x1y1
        call SimulateMoves
        call GetFeedback
        cmp al, 0
        je SKIP
        ; Last move
        mov ch, 1
        mov eax, 01FFh      ; x-1y1
        call SimulateMoves
        call GetFeedback
        cmp al, 0
        je SKIP
    NOT_FORWARD_ONLY:

    mSetFeedback 1           ; If none were valid, set feedback

    SKIP:
    ret
CanPieceMove ENDP

; Confirms whether current player's king has a valid move
; Input: esi (King address), dx (King coords)
; Output: FEEDBACK zero(true), non-zero(false)
CanKingMove PROC uses edx edi
    call CanPieceMove
    ret
CanKingMove ENDP

; Simulates 4 moves by looking at bx then rotating ebx by a byte
; Input: ebx (The moves to do), ch (How many moves to do. Required 1-4), 
;        esi (Moving piece), dx (coords of moving piece)
; Output: Feedback (0 if valid move, else if invalid)
SimulateMoves PROC uses esi eax ebx ecx edx

    SIM_START:
        mov bx, dx                  ; Make copy of source square
        ror edx, 16                 ; stash it
        mov dx, bx                  ; paste copy in destination
        add dx, ax                  ; Add move coords to destination
        test dx, 0F8F8h             ; Check if dl and dh are between 0 and 7 inclusive

        ror edx, 16                 ; Switch back to source
        jnz SKIP_SIM                ; If not in range, skip

        call PreMoveValidation
        call GetFeedback
        cmp al, 0
        jne SKIP_SIM

        call InMoveValidation
        call GetFeedback
        cmp al, 0
        jne SKIP_SIM                ; If there is feedback (!= 0), invalid move

        call PostMoveValidation
        mov bl, al
        call GetFeedback
        cmp al, 0
        mov al, bl
        jne SKIP_SIM                ; If there is feedback (!= 0), invalid move

    ; Valid Move
    call UndoCopyChessboard
    jmp SKIP

    SKIP_SIM:
        ror eax, 8
        dec ch
    jnz SIM_START

    mSetFeedback 1           ; If none were valid, set feedback

    SKIP:        
    ret
SimulateMoves ENDP

; Checks if given square is being defended by current player
; Input: dx (Square coords)
; Output: FEEDBACK (1 if has defender, 0 if not defended)
CheckForSquareDefender PROC uses edx eax bx edi
    ror edx, 16

    mov dl, 7
    mov dh, 7
    
    CHECK_FOR_DEFENEDER:
    mSetFeedback 0
    call PreMoveValidation
    call GetFeedback
    cmp al, 0
    jne NOT_DEFENDER

    mov al, [esi]
    and al, 0Fh
    cmp al, KING
    jne CONTINUE
    mov al, [edi]
    cmp al, 0
    je NOT_DEFENDER
    ror edx, 16
    call CheckForSquareAttacker
    ror edx, 16
    call GetFeedback
    cmp al, 1
    je NOT_DEFENDER

    CONTINUE:
    call InMoveValidation
    call GetFeedback
    cmp al, ERROR_KING_CAPTURE  ; This is for ATTACKERS
    je IS_DEFENDER
    cmp al, 0
    je IS_DEFENDER

    NOT_DEFENDER:
    dec dl
    jns CHECK_FOR_DEFENEDER
    mov dl, 7
    dec dh
    jns CHECK_FOR_DEFENEDER
    mSetFeedback 0
    jmp SKIP

    IS_DEFENDER:
    mSetFeedback 1
    SKIP:
    ret
CheckForSquareDefender ENDP

; Assumes path is valid. Checks if attack path has any defending pieces
; Input: edx start and end positions, ah y jump direction, al x jump direction, cl number of jumps
; Output: FEEDBACK (1 if has defender, 0 if not defended)
CheckPathForDefenders PROC uses esi ecx edx
    SEARCH_START:
    call CheckForSquareDefender
    push ax
    call GetFeedback
    cmp al, 1
    pop ax
    je SKIP

    add dl, al                  ; Move over row
    add dh, ah                  ; Move over column

    dec cl
    jnz SEARCH_START            ; If we still have jumps, continue loop

    SKIP:
    ret
CheckPathForDefenders ENDP

CheckPathForAttackers PROC uses ax
; Temporarily switch turn to the opposite player (We want to move the opposing player's pieces)
    call SwitchTurn
    call CheckPathForDefenders
    call SwitchTurn
    ret
CheckPathForAttackers ENDP

; Checks if given square is being attacked by other player
; Input: dx (Square coords), edi (Coords of piece that has just moved)
; Output: FEEDBACK is either 1 (true) or 0 (false)
CheckForSquareAttacker PROC uses ax
    ; Temporarily switch turn to the opposite player (We want to move the opposing player's pieces)
    call SwitchTurn
    call CheckForSquareDefender
    call SwitchTurn
    ret
CheckForSquareAttacker ENDP

; Input: dx (Square coords), edi (Coords of piece that has just moved)
; Output: cl (numbers of attackers), ch (number of pieces current player has), bx (Coords of last attacker found if any)
CheckForSquareAttackers PROC uses edx edi
    ror edx, 16
    ; Temporarily switch turn to the opposite player (InMoveValidation needs this because we want to move the opposing player's pieces)
    call SwitchTurn

    mov dl, 7
    mov dh, 7
    mov cx, 0
    mov bx, 0
    
    CHECK_FOR_ATTACKER:
    mSetFeedback 0
    call PreMoveValidation
    call GetFeedback
    cmp al, MISMATCH_OWNER
    je IS_DEFENDER
    cmp al, 0
    jne SKIP_MOVE

    call InMoveValidation
    call GetFeedback
    cmp al, ERROR_KING_CAPTURE
    je IS_ATTACKER
    cmp al, 0
    je IS_ATTACKER

    jmp SKIP_MOVE

    IS_ATTACKER:
    mov bx, dx
    inc cl

    jmp SKIP_MOVE

    IS_DEFENDER:
    inc ch
    SKIP_MOVE:
    dec dl
    jns CHECK_FOR_ATTACKER
    mov dl, 7
    dec dh
    jns CHECK_FOR_ATTACKER

    call SwitchTurn
    ret
CheckForSquareAttackers ENDP

;-------;
; 5) UI ;
;-------;

; Prints the chessboard
; Input: edi (last moved piece), al (GAME_STATUS)
PrintChessboard PROC uses esi eax ebx cx dx

    mov cl, 8                           ; cl: columns
    mov ch, 8                           ; ch: rows
    mov dl, 1                           ; dl: incrementer for row/column labels
    mov ebx, 1                          ; ebx: incrementer for esi

    test al, IS_BLACK_TURN
    jnz PrintBlackTurn                  ; If black's turn, go to PrintBlackTurn

    PrintWhiteTurn:
        mov esi, OFFSET CHESSBOARD      ; Move source pointer to start of chessboard
        mov dh, 8                       ; Row labels start at 8...
        neg dl                          ; and count down
        jmp RowStart

    PrintBlackTurn:
        mov esi, OFFSET CHESSBOARD+63   ; Move source pointer to end of chessboard
        mov dh, 1                       ; Row labels start at 1 and count up
        neg ebx                         ; but esi counts down

    ; print the row number
    RowStart:
        mov eax, white + (black*16)     ; Set Text color to white
        call SetTextColor
        movzx eax, dh               
        call WriteDec                   ; Print Row Label
        mWrite <"   ">

    PieceStart:
        call PrintPiece         ; Print piece

        add esi, ebx            ; increment ebx
        dec cl                  ; decrement column counter
        jnz PieceStart          ; If cl != 0, continue printing pieces
        call crlf
        call crlf
        mov cl, 8               ; reset column counter
        add dh, dl              ; increment row label
        dec ch                  ; decrement row counter
        jnz RowStart            ; if ch != 0, continue printing rows

    ; Set Text color to white
    mov eax, white + (black*16)
    call SetTextColor

    ; Print the column labels
    neg dl                      ; Flip label incrementer...
    add dh, dl                  ; and undo the last add (this is important)
    mov cl, 8                   ; reset column counter

    mov al, dh                  ; White's view: dh = 1. Black's view: dh = 8 (without the undo, it would be 0 and 9)
    add al, 96                  ; 'a' - 1

    mWrite <"x   ">             ; Print corner

    ColumnLabel:
        call WriteChar          ; Print column label
        mWrite <"   ">
        add al, dl              ; increment column label
        dec cl                  ; decrement column counter
        jnz ColumnLabel         ; if c != 0, continue printing labels

    call crlf
    call crlf

    ret
PrintChessboard ENDP

; Gets character from esi and prints it
PrintPiece PROC uses edx    ; edx is used in PrintChessboard for nonvolitile temp information

    mov al, BYTE PTR [esi]  ; Get piece
    and al, 0Fh             ; Isolate type

    ; Check which piece type is on the square
    cmp al, PAWN
    je PrintPawn            ; If Pawn

    cmp al, ROOK
    je PrintRook            ; If Rook

    cmp al, KNIGHT
    je PrintKnight          ; If Knight

    cmp al, BISHOP
    je PrintBishop          ; If Bishop

    cmp al, QUEEN
    je PrintQueen           ; If Queen

    cmp al, KING
    je PrintKing            ; If King

    jmp PrintBlank          ; Else

    ; Save character to DL
    PrintPawn:
        mov dl, SYM_PAWN
        jmp CheckColor
    PrintRook:
        mov dl, SYM_ROOK
        jmp CheckColor
    PrintKnight:
        mov dl, SYM_KNIGHT
        jmp CheckColor
    PrintBishop:
        mov dl, SYM_BISHOP
        jmp CheckColor
    PrintQueen:
        mov dl, SYM_QUEEN
        jmp CheckColor
    PrintKing:
        mov dl, SYM_KING
        jmp CheckColor
    PrintBlank:
        mov dl, SYM_BLANK
        jmp ColorDefault    ; Skip the color check
        
    ; Check the color of square
    CheckColor:
        cmp esi, edi
        je ColorChangeToRecentPiece
        mov al, BYTE PTR [esi]      ; Get piece
        and al, IS_BLACK            ; Isolate color
        cmp al, IS_BLACK
        je ColorChangeToBlack
        jne ColorChangeToWhite

    ; Set Color
    ColorChangeToWhite:
        mov eax, yellow + (black*16)        ; White is represented with yellow
        jmp SetPrintColor
    ColorChangeToBlack:
        mov eax, red + (black*16)           ; Black is represented with red
        jmp SetPrintColor
    ColorChangeToRecentPiece:
        mov eax, lightBlue + (black*16)     ; Recent piece is represented with light blue
        jmp SetPrintColor
    ColorDefault:
        mov eax, white + (black*16)         ; Blank squares are represented with white

    SetPrintColor:
    call SetTextColor

    ; Set stored character to al
    mov al, dl
    call WriteChar
    mWrite <"   ">

    ret
PrintPiece ENDP

END