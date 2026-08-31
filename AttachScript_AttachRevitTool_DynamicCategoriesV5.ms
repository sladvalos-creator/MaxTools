try (destroyDialog AttachToolUI) catch()
try (closeRolloutFloater attachFloater) catch()

global attachFloater

-- Each category has a name (used as the merged object's new name)
-- and an array of name-prefixes that get pooled into that category.
struct CategoryDef (catName = "", prefixes = #())

global categoryList = #()

-- Categories are saved here so they persist between 3ds Max sessions.
global attachToolConfigFile = (getDir #plugcfg) + "\\AttachRevitTool_Categories.txt"

rollout AttachToolUI "Revit Auto Attach Tool" width:300 height:690
(
    --------------------------------------------------
    -- TOP CONTROLS
    --------------------------------------------------

    checkbox chkSelectionOnly "Use Selection Only" checked:false
    progressbar pbAttach "" width:270 height:10

    label lblMatMode "Material Handling on Attach:"
    dropdownList ddlMatMode "" items:#("Leave Materials/IDs Alone", "Match Material IDs to Material", "Match Material to Material IDs") selection:1 width:270

    --------------------------------------------------
    -- CATEGORY MANAGER
    --------------------------------------------------

    group "Categories"
    (
        listbox lbCategories "" items:#() height:8 width:270
        edittext edtNewCategory "" text:"" width:175 across:2
        button btnAddCategory "+ Add" width:90
        button btnRenameCategory "Rename" width:85 across:3
        button btnDeleteCategory "Delete" width:85
        button btnDuplicateCategory "Duplicate" width:85
    )

    group "Prefixes in Selected Category"
    (
        listbox lbPrefixes "" items:#() height:8 width:270
        edittext edtNewPrefix "" text:"" width:175 across:2
        button btnAddPrefix "+ Add" width:90
        button btnRemovePrefix "- Remove Selected Prefix" width:270
    )

    group "Actions"
    (
        button btnSelectCategory "Select Objects" width:130 across:2
        button btnAttachCategory "Attach Objects" width:130

        button btnAttachAll "Attach ALL Categories" width:270
        button btnAddToActiveLayer "Add Selected to Active Layer" width:270
        button btnSelectAttachLayer "Select + Attach + Add to Active Layer" width:270
    )

    button btnSaveConfig "Save Categories" width:130 across:2
    button btnLoadConfig "Reload Categories" width:130

    --------------------------------------------------
    -- FUNCTIONS
    --------------------------------------------------

    fn getSourceObjects =
    (
        if chkSelectionOnly.checked then selection as array
        else geometry as array
    )

    fn refreshCategoryListbox =
    (
        lbCategories.items = for c in categoryList collect c.catName
    )

    fn refreshPrefixListbox =
    (
        local idx = lbCategories.selection
        if idx > 0 and idx <= categoryList.count then
            lbPrefixes.items = categoryList[idx].prefixes
        else
            lbPrefixes.items = #()
    )

    fn findCategoryIndexByName nm =
    (
        local result = 0
        for i = 1 to categoryList.count do
            if stricmp categoryList[i].catName nm == 0 do result = i
        result
    )

    fn makeUniqueCategoryName baseName =
    (
        local nm = baseName
        local counter = 1
        while findCategoryIndexByName nm > 0 do
        (
            counter += 1
            nm = baseName + "_" + (counter as string)
        )
        nm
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
        )
        else
        (
            pbAttach.value = 0
            local base = objs[1]
            local matModes = #(#neither, #IDToMat, #MatToID)
            local matMode = matModes[ddlMatMode.selection]

            if isValidNode base then
            (
                if classof base != Editable_mesh do convertToMesh base

                for i = 2 to objs.count do
                (
                    if isValidNode objs[i] then
                    (
                        try
                        (
                            if classof objs[i] != Editable_mesh do convertToMesh objs[i]
                            -- matMode comes from the Material Handling dropdown:
                            -- #neither = leave materials/IDs alone (default)
                            -- #IDToMat = Match Material IDs to Material
                            -- #MatToID = Match Material to Material IDs
                            meshop.attach base objs[i] attachMat:matMode condenseMat:true deleteSourceNode:true
                        )
                        catch()
                    )
                    pbAttach.value = (i as float / objs.count) * 100
                )

                base.name = newName
                centerPivot base
            )

            pbAttach.value = 0
            format "Done: % -> % objects attached\n" newName objs.count
        )
    )

    fn addSelectionToActiveLayer =
    (
        local sel = selection as array
        if sel.count == 0 then
            messageBox "Nothing selected. Select some objects first."
        else
        (
            local activeLayer = LayerManager.current
            for o in sel do activeLayer.addNode o
            format "Added % object(s) to active layer: \"%\"\n" sel.count activeLayer.name
        )
    )

    fn selectAttachAndLayerByCategory idx =
    (
        local prefixArray = categoryList[idx].prefixes
        local catName = categoryList[idx].catName

        -- 1) Select
        selectByPrefixes prefixArray

        -- 2) Attach (this renames the merged object to catName and deletes the rest)
        attachByPrefixes prefixArray catName

        -- 3) Find the resulting merged object and add it to the active layer
        local resultObj = getNodeByName catName
        if resultObj == undefined then
            format "Could not find merged object \"%\" to add to layer (nothing attached?).\n" catName
        else
        (
            select resultObj
            local activeLayer = LayerManager.current
            activeLayer.addNode resultObj
            format "\"%\" attached and added to active layer: \"%\"\n" catName activeLayer.name
        )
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
            format "No objects found for selection: %\n" prefixArray
        else
        (
            select objs
            format "Selected % objects\n" objs.count
        )
    )

    fn saveCategoriesToFile =
    (
        try
        (
            local f = createFile attachToolConfigFile
            for c in categoryList do
            (
                format "CATEGORY:%\n" c.catName to:f
                for p in c.prefixes do format "PREFIX:%\n" p to:f
            )
            close f
            messageBox ("Saved " + (categoryList.count as string) + " categories.")
        )
        catch
        (
            messageBox "Could not save the categories file."
        )
    )

    fn loadCategoriesFromFile =
    (
        categoryList = #()
        try
        (
            if doesFileExist attachToolConfigFile then
            (
                local f = openFile attachToolConfigFile
                if f != undefined then
                (
                    while not eof f do
                    (
                        local ln = readLine f
                        if ln != undefined then
                        (
                            if matchPattern ln pattern:"CATEGORY:*" then
                            (
                                local nm = trimRight (substring ln 10 -1)
                                append categoryList (CategoryDef catName:nm prefixes:#())
                            )
                            else if matchPattern ln pattern:"PREFIX:*" then
                            (
                                local pfx = trimRight (substring ln 8 -1)
                                if categoryList.count > 0 do
                                    append categoryList[categoryList.count].prefixes pfx
                            )
                        )
                    )
                    close f
                )
            )
        )
        catch()

        refreshCategoryListbox()
        lbPrefixes.items = #()
        edtNewCategory.text = ""
        edtNewPrefix.text = ""
    )

    -- Used only the very first time the tool runs (no config file yet),
    -- so it's not starting from a totally blank slate.
    fn loadDefaultCategories =
    (
        categoryList = #(
            CategoryDef catName:"Wall_Internal" prefixes:#("Basic Wall Int"),
            CategoryDef catName:"Wall_External" prefixes:#("Basic Wall Ext"),
            CategoryDef catName:"Ceiling" prefixes:#("Compound Ceiling"),
            CategoryDef catName:"Roof" prefixes:#("Basic Roof"),
            CategoryDef catName:"Slab" prefixes:#("Foundation Slab"),
            CategoryDef catName:"Door" prefixes:#("Door", "HAFELE", "Handle", "JARTON"),
            CategoryDef catName:"Window" prefixes:#("Window", "WIND - Fixed"),
            CategoryDef catName:"WoodTrim" prefixes:#("EXT - Wood", "COLS", "Roof Soffit", "EXT - LambsLeg", "EXT - Bracket Awning", "EXT - Multi window trim"),
            CategoryDef catName:"BrickTrim" prefixes:#("EXT - Brick Trim"),
            CategoryDef catName:"EquipPlumb" prefixes:#("EQUIP", "PLUMB"),
            CategoryDef catName:"Cabinet" prefixes:#("Cabinet", "Drawer")
        )
        refreshCategoryListbox()
    )

    --------------------------------------------------
    -- EVENTS
    --------------------------------------------------

    on AttachToolUI open do
    (
        loadCategoriesFromFile()
        if categoryList.count == 0 do loadDefaultCategories()
    )

    on lbCategories selected sel do
    (
        refreshPrefixListbox()
        if sel > 0 do edtNewCategory.text = categoryList[sel].catName
    )

    on btnAddCategory pressed do
    (
        local nm = trimRight (trimLeft edtNewCategory.text)
        if nm == "" then
            messageBox "Type a category name first."
        else if findCategoryIndexByName nm > 0 then
            messageBox "A category with that name already exists."
        else
        (
            append categoryList (CategoryDef catName:nm prefixes:#())
            edtNewCategory.text = ""
            refreshCategoryListbox()
            lbCategories.selection = categoryList.count
            refreshPrefixListbox()
        )
    )

    on btnRenameCategory pressed do
    (
        local idx = lbCategories.selection
        local nm = trimRight (trimLeft edtNewCategory.text)
        if idx == 0 then
            messageBox "Select a category first."
        else if nm == "" then
            messageBox "Type the new name in the box above, then press Rename."
        else
        (
            categoryList[idx].catName = nm
            refreshCategoryListbox()
            lbCategories.selection = idx
        )
    )

    on btnDeleteCategory pressed do
    (
        local idx = lbCategories.selection
        if idx == 0 then
            messageBox "Select a category first."
        else
        (
            deleteItem categoryList idx
            edtNewCategory.text = ""
            refreshCategoryListbox()
            lbPrefixes.items = #()
        )
    )

    on btnDuplicateCategory pressed do
    (
        local idx = lbCategories.selection
        if idx == 0 then
            messageBox "Select a category first."
        else
        (
            local src = categoryList[idx]
            local nm = makeUniqueCategoryName (src.catName + "_copy")
            append categoryList (CategoryDef catName:nm prefixes:(deepCopy src.prefixes))
            refreshCategoryListbox()
        )
    )

    on btnAddPrefix pressed do
    (
        local idx = lbCategories.selection
        local pfx = trimRight (trimLeft edtNewPrefix.text)
        if idx == 0 then
            messageBox "Select a category first."
        else if pfx == "" then
            messageBox "Type a prefix first."
        else
        (
            append categoryList[idx].prefixes pfx
            edtNewPrefix.text = ""
            refreshPrefixListbox()
        )
    )

    on btnRemovePrefix pressed do
    (
        local cIdx = lbCategories.selection
        local pIdx = lbPrefixes.selection
        if cIdx == 0 then
            messageBox "Select a category first."
        else if pIdx == 0 then
            messageBox "Select a prefix to remove."
        else
        (
            deleteItem categoryList[cIdx].prefixes pIdx
            refreshPrefixListbox()
        )
    )

    on btnSelectCategory pressed do
    (
        local idx = lbCategories.selection
        if idx == 0 then
            messageBox "Select a category first."
        else
            selectByPrefixes categoryList[idx].prefixes
    )

    on btnAttachCategory pressed do undo on
    (
        local idx = lbCategories.selection
        if idx == 0 then
            messageBox "Select a category first."
        else
            attachByPrefixes categoryList[idx].prefixes categoryList[idx].catName
    )

    on btnAttachAll pressed do undo on
    (
        for c in categoryList do attachByPrefixes c.prefixes c.catName
    )

    on btnSaveConfig pressed do saveCategoriesToFile()
    on btnLoadConfig pressed do loadCategoriesFromFile()

    on btnAddToActiveLayer pressed do undo on addSelectionToActiveLayer()

    on btnSelectAttachLayer pressed do undo on
    (
        local idx = lbCategories.selection
        if idx == 0 then
            messageBox "Select a category first."
        else
            selectAttachAndLayerByCategory idx
    )
)

attachFloater = newRolloutFloater "Revit Attach Tool" 330 740
addRollout AttachToolUI attachFloater
