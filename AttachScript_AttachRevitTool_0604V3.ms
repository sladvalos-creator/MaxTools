try (destroyDialog AttachToolUI) catch()
try (closeRolloutFloater attachFloater) catch()

global attachFloater

rollout AttachToolUI "Revit Auto Attach Tool" width:260 height:600
(

    checkbox chkSelectionOnly "Use Selection Only" checked:false
    progressbar pbAttach "" width:220 height:10

    --------------------------------------------------
    -- FUNCTIONS
    --------------------------------------------------

    fn getSourceObjects =
    (
        if chkSelectionOnly.checked then selection as array
        else geometry as array
    )





    fn attachByPrefixes prefixArray newName =
(
    local sourceObjs = getSourceObjects()
    local objs = #()
    
    for p in prefixArray do
    (
        local found = for o in sourceObjs where matchPattern o.name pattern:(p + "*") ignoreCase:true collect o
        join objs found
    )
    
    objs = makeUniqueArray objs
    
    if objs.count == 0 then
    (
        format "No objects found for: %\n" prefixArray
        return undefined
    )
    
    pbAttach.value = 0
    
    local base = objs[1]
    if not isValidNode base then return undefined
    
    -- Convert ONLY if needed
    if classof base != Editable_Poly do convertToPoly base
    
    for i = 2 to objs.count do
    (
        if isValidNode objs[i] then
        (
            try
            (
                if classof objs[i] != Editable_Poly do convertToPoly objs[i]
                
                -- THIS preserves materials properly
                polyop.attach base objs[i]
            )
            catch()
        )
        pbAttach.value = (i as float / objs.count) * 100
    )
    
    base.name = newName
    centerPivot base
    
    pbAttach.value = 0
    
    format "Done: % → % objects attached\n" newName objs.count
)




    fn selectByPrefixes prefixArray =
    (
        local sourceObjs = getSourceObjects()
        local objs = #()
        
        for p in prefixArray do
        (
            local found = for o in sourceObjs where matchPattern o.name pattern:(p + "*") ignoreCase:true collect o
            join objs found
        )
        
        objs = makeUniqueArray objs
        
        if objs.count == 0 then
        (
            format "No objects found for selection: %\n" prefixArray
            return()
        )
        
        select objs
        format "Selected % objects\n" objs.count
    )

    --------------------------------------------------
    -- UI
    --------------------------------------------------

    group "Walls"
    (
        button btnSelectWallInt "Select Int" width:105 across:2
        button btnWallInt "Attach Int" width:105
        
        button btnSelectWallExt "Select Ext" width:105 across:2
        button btnWallExt "Attach Ext" width:105
    )

    group "Architecture"
    (
        button btnSelectCeiling "Select Ceiling" width:105 across:2
        button btnCeiling "Attach Ceiling" width:105

        button btnSelectRoof "Select Roof" width:105 across:2
        button btnRoof "Attach Roof" width:105

        button btnSelectSlab "Select Slab" width:105 across:2
        button btnSlab "Attach Slab" width:105
    )

    group "Openings"
    (
        button btnSelectDoors "Select Doors" width:105 across:2
        button btnDoors "Attach Doors" width:105

        button btnSelectWindows "Select Windows" width:105 across:2
        button btnWindows "Attach Windows" width:105
    )

    group "Details"
    (
        button btnSelectWoodTrim "Select Wood" width:105 across:2
        button btnWoodTrim "Attach Wood" width:105

        button btnSelectBrickTrim "Select Brick" width:105 across:2
        button btnBrickTrim "Attach Brick" width:105
    )

    group "Interior"
    (
        button btnSelectEquip "Select Equip" width:105 across:2
        button btnEquip "Attach Equip" width:105

        button btnSelectCabinet "Select Cabinet" width:105 across:2
        button btnCabinet "Attach Cabinet" width:105
    )

    --------------------------------------------------
    -- BUTTON ACTIONS
    --------------------------------------------------

    -- Walls
    on btnSelectWallInt pressed do selectByPrefixes #("Basic Wall Int")
    on btnWallInt pressed do undo on (attachByPrefixes #("Basic Wall Int") "Wall_Internal")

    on btnSelectWallExt pressed do selectByPrefixes #("Basic Wall Ext")
    on btnWallExt pressed do undo on (attachByPrefixes #("Basic Wall Ext") "Wall_External")

    -- Architecture
    on btnSelectCeiling pressed do selectByPrefixes #("Compound Ceiling")
    on btnCeiling pressed do undo on (attachByPrefixes #("Compound Ceiling") "Ceiling")

    on btnSelectRoof pressed do selectByPrefixes #("Basic Roof")
    on btnRoof pressed do undo on (attachByPrefixes #("Basic Roof") "Roof")

    on btnSelectSlab pressed do selectByPrefixes #("Foundation Slab")
    on btnSlab pressed do undo on (attachByPrefixes #("Foundation Slab") "Slab")

    -- Openings
    on btnSelectDoors pressed do selectByPrefixes #("Door", "HAFELE", "Handle", "JARTON")
    on btnDoors pressed do undo on (attachByPrefixes #("Door", "HAFELE", "Handle", "JARTON") "Door")

    on btnSelectWindows pressed do selectByPrefixes #("Window", "WIND - Fixed")
    on btnWindows pressed do undo on (attachByPrefixes #("Window", "WIND - Fixed") "Window")

    -- Details
    on btnSelectWoodTrim pressed do selectByPrefixes #(
        "EXT - Wood",
        "COLS",
        "Roof Soffit",
        "EXT - LambsLeg",
        "EXT - Bracket Awning",
        "EXT - Multi window trim"
    )
    on btnWoodTrim pressed do undo on (
        attachByPrefixes #(
            "EXT - Wood",
            "COLS",
            "Roof Soffit",
            "EXT - LambsLeg",
            "EXT - Bracket Awning",
            "EXT - Multi window trim"
        ) "WoodTrim"
    )

    on btnSelectBrickTrim pressed do selectByPrefixes #("EXT - Brick Trim")
    on btnBrickTrim pressed do undo on (attachByPrefixes #("EXT - Brick Trim") "BrickTrim")

    -- Interior
    on btnSelectEquip pressed do selectByPrefixes #("EQUIP", "PLUMB")
    on btnEquip pressed do undo on (attachByPrefixes #("EQUIP", "PLUMB") "EquipPlumb")

    on btnSelectCabinet pressed do selectByPrefixes #("Cabinet", "Drawer")
    on btnCabinet pressed do undo on (attachByPrefixes #("Cabinet", "Drawer") "Cabinet")

)

attachFloater = newRolloutFloater "Revit Attach Tool" 280 620
addRollout AttachToolUI attachFloater