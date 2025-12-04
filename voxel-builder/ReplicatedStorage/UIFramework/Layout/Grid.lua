--[[
	Grid - Screen grid system for consistent UI layouts

	The screen is divided into a virtual grid (24 columns x 48 rows)
	UI components are positioned and sized by specifying grid cells
	This ensures consistent layouts across all screen sizes
]]

local Grid = {}

-- ============================================================================
-- GRID CONFIGURATION
-- ============================================================================
Grid.Grid = {
	columns = 24,       -- Number of horizontal grid cells
	rows = 48,          -- Number of vertical grid cells
	paddingCells = 0.5, -- Padding in grid cell units
}

-- ============================================================================
-- GRID TO UDIM2
-- ============================================================================
-- Convert grid position to UDim2
-- @param col: Starting column (0-indexed from left)
-- @param row: Starting row (0-indexed from top)
-- @param colSpan: Number of columns to span
-- @param rowSpan: Number of rows to span
-- @return position: UDim2 for Position
-- @return size: UDim2 for Size
function Grid.gridToUDim2(col, row, colSpan, rowSpan)
	local grid = Grid.Grid
	local cellWidth = 1 / grid.columns
	local cellHeight = 1 / grid.rows

	local position = UDim2.new(col * cellWidth, 0, row * cellHeight, 0)
	local size = UDim2.new(colSpan * cellWidth, 0, rowSpan * cellHeight, 0)

	return position, size
end

-- ============================================================================
-- GRID SIZE
-- ============================================================================
-- Get size UDim2 from grid cell spans
-- @param colSpan: Number of columns to span
-- @param rowSpan: Number of rows to span
-- @return UDim2: Size
function Grid.gridSize(colSpan, rowSpan)
	local grid = Grid.Grid
	return UDim2.new(colSpan / grid.columns, 0, rowSpan / grid.rows, 0)
end

-- ============================================================================
-- GRID POSITION
-- ============================================================================
-- Get position UDim2 from grid coordinates
-- @param col: Column (0-indexed from left)
-- @param row: Row (0-indexed from top)
-- @return UDim2: Position
function Grid.gridPosition(col, row)
	local grid = Grid.Grid
	return UDim2.new(col / grid.columns, 0, row / grid.rows, 0)
end

-- ============================================================================
-- GRID CENTERED X
-- ============================================================================
-- Position element centered horizontally at specific row with span
-- @param colSpan: Width in grid columns
-- @param row: Row position (from top)
-- @param rowSpan: Height in grid rows
-- @return position: UDim2 (centered)
-- @return size: UDim2
function Grid.gridCenteredX(colSpan, row, rowSpan)
	local grid = Grid.Grid
	local startCol = (grid.columns - colSpan) / 2

	local position = UDim2.new(startCol / grid.columns, 0, row / grid.rows, 0)
	local size = UDim2.new(colSpan / grid.columns, 0, rowSpan / grid.rows, 0)

	return position, size
end

-- ============================================================================
-- GRID BOTTOM CENTERED
-- ============================================================================
-- Position element anchored to bottom, centered horizontally
-- @param colSpan: Width in grid columns
-- @param rowSpan: Height in grid rows
-- @param bottomOffset: Rows from bottom (default 0)
-- @return position: UDim2 (use with AnchorPoint 0.5, 1)
-- @return size: UDim2
function Grid.gridBottomCentered(colSpan, rowSpan, bottomOffset)
	local grid = Grid.Grid
	bottomOffset = bottomOffset or 0

	-- Position at center-x, bottom minus offset
	local position = UDim2.new(0.5, 0, 1 - (bottomOffset / grid.rows), 0)
	local size = UDim2.new(colSpan / grid.columns, 0, rowSpan / grid.rows, 0)

	return position, size
end

-- ============================================================================
-- GRID ABOVE BOTTOM
-- ============================================================================
-- Position element above another element (by row offset from bottom)
-- @param colSpan: Width in grid columns
-- @param rowSpan: Height in grid rows
-- @param belowRowSpan: Height of element below (in rows)
-- @param gap: Gap in grid rows between elements
-- @param bottomOffset: How far the bottom element is from screen bottom (in rows)
-- @return position: UDim2 (use with AnchorPoint 0.5, 1)
-- @return size: UDim2
function Grid.gridAboveBottom(colSpan, rowSpan, belowRowSpan, gap, bottomOffset)
	local grid = Grid.Grid
	gap = gap or 0.3
	bottomOffset = bottomOffset or 0

	-- Calculate: start from bottom, go up by (bottomOffset + belowRowSpan + gap)
	local rowFromBottom = bottomOffset + belowRowSpan + gap
	local position = UDim2.new(0.5, 0, 1 - (rowFromBottom / grid.rows), 0)
	local size = UDim2.new(colSpan / grid.columns, 0, rowSpan / grid.rows, 0)

	return position, size
end

-- ============================================================================
-- GRID TOP CENTERED
-- ============================================================================
-- Position element anchored to top, centered horizontally
-- @param colSpan: Width in grid columns
-- @param rowSpan: Height in grid rows
-- @param topOffset: Rows from top (default 0)
-- @return position: UDim2 (use with AnchorPoint 0.5, 0)
-- @return size: UDim2
function Grid.gridTopCentered(colSpan, rowSpan, topOffset)
	local grid = Grid.Grid
	topOffset = topOffset or 0

	local position = UDim2.new(0.5, 0, topOffset / grid.rows, 0)
	local size = UDim2.new(colSpan / grid.columns, 0, rowSpan / grid.rows, 0)

	return position, size
end

return Grid
