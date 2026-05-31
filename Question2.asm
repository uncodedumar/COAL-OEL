TITLE Student Performance Analytics System (MASM + Irvine32)

INCLUDE Irvine32.inc

; Define Constants
MAX_STUDENTS     EQU 100
CAT_EXCELLENT   EQU 1
CAT_AVERAGE     EQU 2
CAT_AT_RISK     EQU 3

.data
    ; ---- Database Storage (Parallel Arrays) ----
    studentIDs          DWORD MAX_STUDENTS DUP(0)
    attendanceData      DWORD MAX_STUDENTS DUP(0)  ; Percentages (0-100)
    quizMarks           DWORD MAX_STUDENTS DUP(0)  ; (0-100)
    assignmentMarks     DWORD MAX_STUDENTS DUP(0)  ; (0-100)
    labScores           DWORD MAX_STUDENTS DUP(0)  ; (0-100)
    predictedCategories DWORD MAX_STUDENTS DUP(0)  ; 1=Excellent, 2=Average, 3=At Risk
    currentCount        DWORD 0                    ; Tracks active records

    ; ---- UI & Menu Strings ----
    menuStr BYTE "===================================================", 0dh, 0ah
            BYTE "       STUDENT PERFORMANCE ANALYTICS SYSTEM        ", 0dh, 0ah
            BYTE "===================================================", 0dh, 0ah
            BYTE "1. Add New Student Record", 0dh, 0ah
            BYTE "2. Display Complete Analytics Report", 0dh, 0ah
            BYTE "3. Search Student by ID", 0dh, 0ah
            BYTE "4. Filter Students by Category", 0dh, 0ah
            BYTE "5. Update/Fix Invalid Record", 0dh, 0ah
            BYTE "6. Exit System", 0dh, 0ah
            BYTE "Enter your choice (1-6): ", 0

    ; ---- Input Prompts ----
    promptID      BYTE "Enter Student ID (Positive Integer): ", 0
    promptAtt     BYTE "Enter Attendance Percentage (0-100): ", 0
    promptQuiz    BYTE "Enter Quiz Marks (0-100): ", 0
    promptAssign  BYTE "Enter Assignment Marks (0-100): ", 0
    promptLab     BYTE "Enter Lab Score (0-100): ", 0
    promptSearch  BYTE "Enter Student ID to Search: ", 0
    promptCatFilter BYTE "Enter Category to Filter (1=Excellent, 2=Average, 3=At Risk): ", 0

    ; ---- Error & Validation Messages ----
    errMaxLimit   BYTE "Error: Database is full! Cannot add more records.", 0dh, 0ah, 0
    errDuplicate  BYTE "Error: Student ID already exists in the system.", 0dh, 0ah, 0
    errInvalidInp BYTE "Error: Invalid input range. Must be between 0 and 100.", 0dh, 0ah, 0
    errEmptyDB    BYTE "Error: Database is empty. No records to process.", 0dh, 0ah, 0
    errNotFound   BYTE "Error: Student record not found.", 0dh, 0ah, 0
    errOverflow   BYTE "Warning: Arithmetic overflow detected during calculations!", 0dh, 0ah, 0
    errInvalidCat BYTE "Error: Invalid category chosen.", 0dh, 0ah, 0

    ; ---- Output Formatting Strings ----
    lblReportHead BYTE "ID        | Att% | Quiz | Asgmt | Lab  | Calculated Avg | Category", 0dh, 0ah
                  BYTE "------------------------------------------------------------------", 0dh, 0ah, 0
    lblExcellent  BYTE "Excellent", 0
    lblAverage    BYTE "Average", 0
    lblAtRisk     BYTE "At Risk", 0
    lblSpacer     BYTE "       | ", 0
    lblDivider    BYTE " | ", 0
    msgSuccess    BYTE "Record updated successfully!", 0dh, 0ah, 0
    msgPressKey   BYTE 0dh, 0ah, "Press any key to return to menu...", 0dh, 0ah, 0

.code
main PROC
    catLoop:
        call Clrscr
        mov edx, OFFSET menuStr
        call WriteString
        
        call ReadInt
        call Crlf

        cmp eax, 1
        je  optAdd
        cmp eax, 2
        je  optDisplay
        cmp eax, 3
        je  optSearch
        cmp eax, 4
        je  optFilter
        cmp eax, 5
        je  optUpdate
        cmp eax, 6
        je  optExit
        jmp catLoop ; Invalid menu input, redisplay

    optAdd:
        call AddStudentRecord
        jmp doneChoice
    optDisplay:
        call DisplayAnalyticsReport
        jmp doneChoice
    optSearch:
        call SearchByID
        jmp doneChoice
    optFilter:
        call FilterByCategory
        jmp doneChoice
    optUpdate:
        call UpdateRecord
        jmp doneChoice
    optExit:
        exit

    doneChoice:
        mov edx, OFFSET msgPressKey
        call WriteString
        call ReadChar
        jmp catLoop
main ENDP

;------------------------------------------------------------------
; AddStudentRecord
; Prompts user for validation-checked values, maps to structures,
; calculates dynamic prediction rating, and appends to data sets.
;------------------------------------------------------------------
AddStudentRecord PROC
    pushad

    ; Check Max Limit
    mov eax, currentCount
    cmp eax, MAX_STUDENTS
    jb  roomAvailable
    mov edx, OFFSET errMaxLimit
    call WriteString
    jmp exitAdd

roomAvailable:
    ; Input Student ID
    mov edx, OFFSET promptID
    call WriteString
    call ReadInt
    mov ebx, eax ; Keep track of ID temporarily

    ; Check Duplicate ID
    mov ecx, currentCount
    xor esi, esi
    cmp ecx, 0
    je  idValidated
checkDupLoop:
    cmp studentIDs[esi*4], ebx
    je  dupError
    inc esi
    loop checkDupLoop
    jmp idValidated

dupError:
    mov edx, OFFSET errDuplicate
    call WriteString
    jmp exitAdd

idValidated:
    ; Read and validate Attendance
readAtt:
    mov edx, OFFSET promptAtt
    call WriteString
    call ReadInt
    cmp eax, 0
    jl  invalidAtt
    cmp eax, 100
    jg  invalidAtt
    mov edi, currentCount
    mov attendanceData[edi*4], eax
    jmp readQuiz

invalidAtt:
    mov edx, OFFSET errInvalidInp
    call WriteString
    jmp readAtt

    ; Read and validate Quiz Marks
readQuiz:
    mov edx, OFFSET promptQuiz
    call WriteString
    call ReadInt
    cmp eax, 0
    jl  invalidQz
    cmp eax, 100
    jg  invalidQz
    mov quizMarks[edi*4], eax
    jmp readAssign

invalidQz:
    mov edx, OFFSET errInvalidInp
    call WriteString
    jmp readQuiz

    ; Read and validate Assignment Marks
readAssign:
    mov edx, OFFSET promptAssign
    call WriteString
    call ReadInt
    cmp eax, 0
    jl  invalidAsg
    cmp eax, 100
    jg  invalidAsg
    mov assignmentMarks[edi*4], eax
    jmp readLab

invalidAsg:
    mov edx, OFFSET errInvalidInp
    call WriteString
    jmp readAssign

    ; Read and validate Lab Marks
readLab:
    mov edx, OFFSET promptLab
    call WriteString
    call ReadInt
    cmp eax, 0
    jl  invalidLab
    cmp eax, 100
    jg  invalidLab
    mov labScores[edi*4], eax
    jmp completeInsertion

invalidLab:
    mov edx, OFFSET errInvalidInp
    call WriteString
    jmp readLab

completeInsertion:
    ; Store ID safely now
    mov studentIDs[edi*4], ebx

    ; Calculate Category via Prediction Subroutine
    ; Inputs passed via registers: EAX=Att, EBX=Quiz, ECX=Assign, EDX=Lab
    mov eax, attendanceData[edi*4]
    mov ebx, quizMarks[edi*4]
    mov ecx, assignmentMarks[edi*4]
    mov edx, labScores[edi*4]
    call PredictCategoryProc
    
    ; Save output Category
    mov predictedCategories[edi*4], eax
    
    inc currentCount ; Update system counts

exitAdd:
    popad
    ret
AddStudentRecord ENDP

;------------------------------------------------------------------
; PredictCategoryProc
; Takes variables via EAX, EBX, ECX, EDX. Returns category code in EAX.
; Demonstrates internal register preservation and arithmetic check.
;------------------------------------------------------------------
PredictCategoryProc PROC
    ; Save working registers used during logic checks
    push ebx
    push ecx
    push edx
    push esi

    mov esi, eax ; Store attendance reference safely in ESI

    ; Check critical rule: If attendance < 75%, immediately mark "At Risk"
    cmp esi, 75
    jl  markAtRisk

    ; Calculate cumulative dynamic mean score
    ; Average = (Quiz + Assignment + Lab) / 3
    xor eax, eax
    add eax, ebx
    into ; Check overflow edge case on addition
    add eax, ecx
    into
    add eax, edx
    into

    mov edx, 0
    mov ebx, 3
    div ebx ; EAX contains Academic Average

    ; Run categorical classification thresholds
    cmp eax, 85
    jae markExcellent
    cmp eax, 60
    jae markAverage
    jmp markAtRisk

markExcellent:
    mov eax, CAT_EXCELLENT
    jmp finishPrediction
markAverage:
    mov eax, CAT_AVERAGE
    jmp finishPrediction
markAtRisk:
    mov eax, CAT_AT_RISK

finishPrediction:
    pop esi
    pop edx
    pop ecx
    pop ebx
    ret
PredictCategoryProc ENDP

;------------------------------------------------------------------
; DisplayAnalyticsReport
; Prints formatting-aligned layout metrics of system records
;------------------------------------------------------------------
DisplayAnalyticsReport PROC
    pushad
    
    cmp currentCount, 0
    jne processPrinting
    mov edx, OFFSET errEmptyDB
    call WriteString
    jmp exitReport

processPrinting:
    mov edx, OFFSET lblReportHead
    call WriteString

    mov ecx, currentCount
    xor esi, esi

printLoop:
    ; Student ID
    mov eax, studentIDs[esi*4]
    call WriteDec
    mov edx, OFFSET lblSpacer
    call WriteString

    ; Attendance
    mov eax, attendanceData[esi*4]
    call WriteDec
    mov edx, OFFSET lblDivider
    call WriteString

    ; Quiz
    mov eax, quizMarks[esi*4]
    call WriteDec
    mov edx, OFFSET lblDivider
    call WriteString

    ; Assignment
    mov eax, assignmentMarks[esi*4]
    call WriteDec
    mov edx, OFFSET lblDivider
    call WriteString

    ; Lab
    mov eax, labScores[esi*4]
    call WriteDec
    mov edx, OFFSET lblDivider
    call WriteString

    ; Calculate & Print Calculated Average for clarity
    push ecx
    mov eax, quizMarks[esi*4]
    add eax, assignmentMarks[esi*4]
    add eax, labScores[esi*4]
    mov edx, 0
    mov ecx, 3
    div ecx
    call WriteDec
    pop ecx
    
    mov edx, OFFSET lblDivider
    call WriteString

    ; Category Print Control Block
    mov eax, predictedCategories[esi*4]
    cmp eax, CAT_EXCELLENT
    je  prExcellent
    cmp eax, CAT_AVERAGE
    je  prAverage
    
    mov edx, OFFSET lblAtRisk
    jmp printCatName

prExcellent:
    mov edx, OFFSET lblExcellent
    jmp printCatName
prAverage:
    mov edx, OFFSET lblAverage

printCatName:
    call WriteString
    call Crlf
    
    inc esi
    loop printLoop

exitReport:
    popad
    ret
DisplayAnalyticsReport ENDP

;------------------------------------------------------------------
; SearchByID
; Locates matching records instantly using target IDs.
;------------------------------------------------------------------
SearchByID PROC
    pushad

    cmp currentCount, 0
    jne runSearch
    mov edx, OFFSET errEmptyDB
    call WriteString
    jmp exitSearch

runSearch:
    mov edx, OFFSET promptSearch
    call WriteString
    call ReadInt
    mov ebx, eax ; Target ID

    mov ecx, currentCount
    xor esi, esi

searchLoop:
    cmp studentIDs[esi*4], ebx
    je  matchFound
    inc esi
    loop searchLoop

    ; Checked all elements, no match
    mov edx, OFFSET errNotFound
    call WriteString
    jmp exitSearch

matchFound:
    call Crlf
    mov edx, OFFSET lblReportHead
    call WriteString
    
    ; Duplicate unified output rendering logic for unique index [ESI]
    mov eax, studentIDs[esi*4]
    call WriteDec
    mov edx, OFFSET lblSpacer
    call WriteString
    mov eax, attendanceData[esi*4]
    call WriteDec
    mov edx, OFFSET lblDivider
    call WriteString
    mov eax, quizMarks[esi*4]
    call WriteDec
    mov edx, OFFSET lblDivider
    call WriteString
    mov eax, assignmentMarks[esi*4]
    call WriteDec
    mov edx, OFFSET lblDivider
    call WriteString
    mov eax, labScores[esi*4]
    call WriteDec
    mov edx, OFFSET lblDivider
    call WriteString
    
    mov eax, quizMarks[esi*4]
    add eax, assignmentMarks[esi*4]
    add eax, labScores[esi*4]
    mov edx, 0
    mov edi, 3
    div edi
    call WriteDec
    mov edx, OFFSET lblDivider
    call WriteString

    mov eax, predictedCategories[esi*4]
    cmp eax, CAT_EXCELLENT
    je  sfExc
    cmp eax, CAT_AVG
    je  sfAvg
    mov edx, OFFSET lblAtRisk
    jmp sfDisp
sfExc:
    mov edx, OFFSET lblExcellent
    jmp sfDisp
sfAvg:
    mov edx, OFFSET lblAverage
sfDisp:
    call WriteString
    call Crlf

exitSearch:
    popad
    ret
SearchByID ENDP

;------------------------------------------------------------------
; FilterByCategory
; Traverses structure arrays printing matches for a target tier
;------------------------------------------------------------------
FilterByCategory PROC
    pushad

    cmp currentCount, 0
    jne runFilter
    mov edx, OFFSET errEmptyDB
    call WriteString
    jmp exitFilter

runFilter:
    mov edx, OFFSET promptCatFilter
    call WriteString
    call ReadInt
    
    cmp eax, 1
    jl  badCat
    cmp eax, 3
    jg  badCat
    mov ebx, eax ; Target category search constraint
    
    call Crlf
    mov edx, OFFSET lblReportHead
    call WriteString

    mov ecx, currentCount
    xor esi, esi
    mov edi, 0 ; Match tracker flags

filterLoop:
    cmp predictedCategories[esi*4], ebx
    jne skipFilterPrint
    
    inc edi ; Indicate matches found
    mov eax, studentIDs[esi*4]
    call WriteDec
    mov edx, OFFSET lblSpacer
    call WriteString
    mov eax, attendanceData[esi*4]
    call WriteDec
    mov edx, OFFSET lblDivider
    call WriteString
    mov eax, quizMarks[esi*4]
    call WriteDec
    mov edx, OFFSET lblDivider
    call WriteString
    mov eax, assignmentMarks[esi*4]
    call WriteDec
    mov edx, OFFSET lblDivider
    call WriteString
    mov eax, labScores[esi*4]
    call WriteDec
    mov edx, OFFSET lblDivider
    call WriteString

    push ecx
    mov eax, quizMarks[esi*4]
    add eax, assignmentMarks[esi*4]
    add eax, labScores[esi*4]
    mov edx, 0
    mov ecx, 3
    div ecx
    call WriteDec
    pop ecx
    mov edx, OFFSET lblDivider
    call WriteString

    cmp ebx, CAT_EXCELLENT
    je  flExc
    cmp ebx, CAT_AVERAGE
    je  flAvg
    mov edx, OFFSET lblAtRisk
    jmp flDisp
flExc:
    mov edx, OFFSET lblExcellent
    jmp flDisp
flAvg:
    mov edx, OFFSET lblAverage
flDisp:
    call WriteString
    call Crlf

skipFilterPrint:
    inc esi
    loop filterLoop
    
    cmp edi, 0
    jne exitFilter
    mov edx, OFFSET errNotFound
    call WriteString
    jmp exitFilter

badCat:
    mov edx, OFFSET errInvalidCat
    call WriteString

exitFilter:
    popad
    ret
FilterByCategory ENDP

;------------------------------------------------------------------
; UpdateRecord
; Searches for an existing ID, updates scores with range checks,
; and recalibrates performance classifications.
;------------------------------------------------------------------
UpdateRecord PROC
    pushad

    cmp currentCount, 0
    jne runUpdate
    mov edx, OFFSET errEmptyDB
    call WriteString
    jmp exitUpdate

runUpdate:
    mov edx, OFFSET promptSearch
    call WriteString
    call ReadInt
    mov ebx, eax 

    mov ecx, currentCount
    xor esi, esi

findUpdateLoop:
    cmp studentIDs[esi*4], ebx
    je  foundForUpdate
    inc esi
    loop findUpdateLoop

    mov edx, OFFSET errNotFound
    call WriteString
    jmp exitUpdate

foundForUpdate:
    ; ID match validated at tracking point ESI. Update inputs sequentially:
uAtt:
    mov edx, OFFSET promptAtt
    call WriteString
    call ReadInt
    cmp eax, 0
    jl  badUAtt
    cmp eax, 100
    jg  badUAtt
    mov attendanceData[esi*4], eax
    jmp uQuiz
badUAtt:
    mov edx, OFFSET errInvalidInp
    call WriteString
    jmp uAtt

uQuiz:
    mov edx, OFFSET promptQuiz
    call WriteString
    call ReadInt
    cmp eax, 0
    jl  badUqz
    cmp eax, 100
    jg  badUqz
    mov quizMarks[esi*4], eax
    jmp uAsg
badUqz:
    mov edx, OFFSET errInvalidInp
    call WriteString
    jmp uQuiz

uAsg:
    mov edx, OFFSET promptAssign
    call WriteString
    call ReadInt
    cmp eax, 0
    jl  badUasg
    cmp eax, 100
    jg  badUasg
    mov assignmentMarks[esi*4], eax
    jmp uLab
badUasg:
    mov edx, OFFSET errInvalidInp
    call WriteString
    jmp uAsg

uLab:
    mov edx, OFFSET promptLab
    call WriteString
    call ReadInt
    cmp eax, 0
    jl  badUlab
    cmp eax, 100
    jg  badUlab
    mov labScores[esi*4], eax
    jmp completeUpdate
badUlab:
    mov edx, OFFSET errInvalidInp
    call WriteString
    jmp uLab

completeUpdate:
    ; Recalculate dynamic prediction profiles
    mov eax, attendanceData[esi*4]
    mov ebx, quizMarks[esi*4]
    mov ecx, assignmentMarks[esi*4]
    mov edx, labScores[esi*4]
    call PredictCategoryProc
    
    mov predictedCategories[esi*4], eax
    
    mov edx, OFFSET msgSuccess
    call WriteString

exitUpdate:
    popad
    ret
UpdateRecord ENDP

END main