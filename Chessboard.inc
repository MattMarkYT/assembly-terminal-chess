COMMENT !

Procedures:
; 1) Initialization ;

InitChessboard PROTO
    -- Resets the Chessboard to default

; 2) Input Validation ;

PreMoveValidation PROTO
    -- A series of premove validations
    -- Input: edx (Position in this order: y2x2y1x1)
    -- Output: Feedback (0 if valid move, else if invalid), esi (source square), edi (destination square)

InMoveValidation PROTO
    -- Checks if the given coords match a move type (parallel, diagonal, etc),
    -- Then checks if path is valid
    -- Input: edx (Position in this order: y2x2y1x1), esi (source square), edi (destination square)
    -- Output: Feedback (0 if valid move, else if invalid), edi (moved to captured piece if en passant)

CheckPath PROTO
    -- Checks the path between source and destination to see if it's valid
    -- Input: esi starting position, edi ending position, ah y jump direction, al x jump direction, 
    --        cl number of jumps, bh max number of jumps for piece type

PostMoveValidation PROTO
    -- Confirms that the move is valid by testing it on a copy of the chessboard
    -- Input: esi (starting square), edi (ending square), edx (move coords)

; 3) Helpers ;

GetChessboardEsi PROTO
    -- Output: esi (start address of Chessboard)

GetChessboardEdi PROTO
    -- Output: edi (start address of Chessboard)

GetPieceLogic PROTO
    -- Input: esi (square to copy data from)
    -- Output: bl (Move Abilities), bh max # of jumps, FEEDBACK (EMPTY_SQUARE_MOVE)

CopyChessboard PROTO
    -- Copies CHESSBOARD to CHESSBOARD_COPY

UndoCopyChessboard PROTO
    -- Copies CHESSBOARD_COPY back to CHESSBOARD

; 4) Checkers ;

CheckInsufficientMaterial PROTO
    -- Checks if players have insufficient material stalemate
    -- Output: Zero flag (1 if stalemate, 0 if not stalemate)

HasValidMoves PROTO
    -- Checks if current player has any moves left
    -- Output: Zero flag (1 if true, 0 if false)

CanPieceMove PROTO
    -- Confirms whether given piece has a valid move
    -- Input: esi (moving piece), dx (piece coordinates)
    -- Output: Feedback (0 for valid move, else for no valid move)

CanKingMove PROTO
    -- Confirms whether current player's king has a valid move
    -- Input: dx (King)
    -- Output: Feedback (0 for valid move, else for no valid move)

SimulateMoves PROTO
    -- Simulates 4 moves by looking at bx then rotating ebx by a byte
    -- Input: ebx (The moves to do), ch (How many moves to do. Required 1-4), 
    --        esi (Moving piece), dx (coords of moving piece)
    -- Output: Feedback (0 if valid move, else if invalid)

CheckForSquareDefender PROTO
    -- Checks if given square is being defended by current player
    -- Input: dx (Square coords), edi (Coords of piece that has just moved)
    -- Output: FEEDBACK (1 if has defender, 0 if not defended)

CheckPathForDefenders PROTO
    -- Assumes path is valid. Checks if attack path has any defending pieces
    -- Input: dx starting position, ah y jump direction, al x jump direction, cl number of jumps
    -- Output: FEEDBACK (1 if has defender, 0 if not defended)

CheckForSquareAttacker PROTO
    -- Checks if given square is being attacked by other player
    -- Input: dx (Square coords), edi (Coords of piece that has just moved)
    -- Output: FEEDBACK (1 if is attacked, 0 if not attacked)

CheckForSquareAttackers PROTO
    -- Input: dx (Square coords), edi (Coords of piece that has just moved)
    -- Output: cl (numbers of attackers), ch (number of pieces current player has), bx (Coords of last attacker found if any)

; 5) UI ;

PrintChessboard PROTO
    -- Prints CHESSBOARD

PrintPiece PROTO
    -- Used by PrintChessboard to print pieces

END COMMENT !

; 1) Initialization
InitChessboard PROTO

; 2) Input Validation
PreMoveValidation PROTO
InMoveValidation PROTO
CheckPath PROTO
PostMoveValidation PROTO

; 3) Helpers
GetChessboardEsi PROTO
GetChessboardEdi PROTO
GetPieceLogic PROTO
CopyChessboard PROTO
UndoCopyChessboard PROTO

; 4) Checkers
CheckInsufficientMaterial PROTO
HasValidMoves PROTO
CanPieceMove PROTO
CanKingMove PROTO
SimulateMoves PROTO
CheckForSquareDefender PROTO
CheckPathForDefenders PROTO
CheckForSquareAttacker PROTO
CheckForSquareAttackers PROTO

; 5) UI
PrintChessboard PROTO
PrintPiece PROTO


; Symbols
SYM_KING    EQU "K"
SYM_QUEEN   EQU "Q"
SYM_KNIGHT  EQU "N"
SYM_BISHOP  EQU "B"
SYM_ROOK    EQU "R"
SYM_PAWN    EQU "p"
SYM_BLANK   EQU "-"

; Piece Types
KING    EQU 01h
QUEEN   EQU 02h
KNIGHT  EQU 03h
BISHOP  EQU 04h
ROOK    EQU 05h
PAWN    EQU 06h
CASTLE  EQU 0FFh    ; Not a piece, but is used in ChessHistory to check for a castle

; Piece Data
IS_BLACK            EQU 10000000b   ; WHITE 0 / BLACK 1
HAS_MOVED           EQU 01000000b   ; The piece has moved
WAS_EN_PASSANTED    EQU 00100000b   ; This is used in ChessHistory.asm to save if move was en passant
IS_EN_PASSANTABLE   EQU 00010000b   ; The piece is en passantable

NO_EN_PASSANT       EQU 11101111b   ; Clear en passant mask

; Movement Abilities
DIAGONAL        EQU 00000001b
PARALLEL        EQU 00000010b
LSHAPE          EQU 00000100b
FORWARD_ONLY    EQU 00001000b

; Default Black Pieces
BLACK_KING      EQU 81h
BLACK_QUEEN     EQU 82h
BLACK_KNIGHT    EQU 83h
BLACK_BISHOP    EQU 84h
BLACK_ROOK      EQU 85h
BLACK_PAWN      EQU 86h

; CASTLE POSITIONS
POS_CASTLE      EQU 6
NEG_CASTLE      EQU 2