# Multi-Crop Feature Implementation

## Overview
The farmer registration system has been updated to support multiple crops per farmer with individual land area tracking, replacing the previous single crop/land area limitation.

## Changes Made

### 1. Data Model (`lib/services/farmer_service.dart`)

#### New CropEntry Class
```dart
class CropEntry {
  final String cropType;
  final double landArea;
  
  CropEntry({required this.cropType, required this.landArea});
  
  Map<String, dynamic> toMap() => {
    'cropType': cropType,
    'landArea': landArea,
  };
  
  factory CropEntry.fromMap(Map<String, dynamic> map) => CropEntry(
    cropType: map['cropType'] ?? '',
    landArea: (map['landArea'] ?? 0).toDouble(),
  );
}
```

#### Updated Farmer Class
- **Replaced:** `cropType` (String), `landArea` (double)
- **With:** `crops` (List<CropEntry>)
- **Added Getters:**
  - `totalLandArea`: Sum of all crop land areas
  - `cropTypesString`: Comma-separated list of crop types (e.g., "Cotton, Wheat, Paddy")

#### Modified Service Methods
- `addFarmer()`: Now accepts `List<CropEntry> crops` parameter
- `updateFarmer()`: Now accepts `List<CropEntry> crops` parameter
- Both methods serialize crops to JSONB format for database storage

### 2. User Interface (`lib/screens/rae/farmer_list_screen.dart`)

#### Registration Dialog
- **Replaced:** Single crop type and land area text fields
- **With:** Dynamic list of crop entries

#### Features:
- ✅ Add multiple crops with individual land areas
- ✅ Remove button for each crop (shows when >1 crop)
- ✅ "+ Add Crop" button to add new entries
- ✅ Visual distinction with colored containers
- ✅ Form validation for each crop entry
- ✅ Supports editing existing farmers with all their crops

#### Farmer Display Cards
- Shows comma-separated crop types
- Displays total land area across all crops
- Example: "Cotton, Wheat" → "8.5 acres"

### 3. Dashboard (`lib/screens/dashboard/rae_dashboard.dart`)

#### Stats Calculation
- Updated to use `farmer.totalLandArea` for aggregating total land under management
- Correctly sums across all crops for all farmers

### 4. Database Schema (`SETUP_FARMERS_TABLE.sql`)

#### New Schema
```sql
CREATE TABLE farmers (
  id UUID PRIMARY KEY,
  rae_uid TEXT NOT NULL,
  name TEXT NOT NULL,
  village TEXT NOT NULL DEFAULT '',
  phone TEXT NOT NULL DEFAULT '',
  crops JSONB NOT NULL DEFAULT '[]'::jsonb,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

#### JSONB Format
```json
[
  {"cropType": "Cotton", "landArea": 5.0},
  {"cropType": "Wheat", "landArea": 3.5},
  {"cropType": "Paddy", "landArea": 2.0}
]
```

#### Migration Support
The SQL script includes automatic migration from old schema:
- Detects if old `crop_type`/`land_area` columns exist
- Converts existing data to new JSONB format
- Preserves all existing farmer data
- Optional: Remove old columns after verification

#### Indexes
- GIN index on `crops` column for efficient JSONB queries
- Standard indexes on `rae_uid`, `village`, `created_at`

## Database Setup/Migration

### For New Installations
Run the updated `SETUP_FARMERS_TABLE.sql` script in Supabase SQL Editor. It will:
1. Create the `farmers` table with `crops` JSONB column
2. Set up all necessary indexes
3. Enable realtime subscriptions

### For Existing Installations
The script is backward-compatible and will:
1. Add `crops` column if it doesn't exist
2. Automatically migrate existing crop_type/land_area data to new format
3. Keep old columns for safety (can be removed manually after verification)

### Post-Migration Verification
```sql
-- View converted data
SELECT id, name, crops, crop_type, land_area 
FROM farmers 
LIMIT 5;

-- After confirming data is correct, optionally remove old columns:
-- ALTER TABLE farmers DROP COLUMN crop_type;
-- ALTER TABLE farmers DROP COLUMN land_area;
```

## Usage Example

### Registering a Farmer with Multiple Crops
1. Click "+ Register Farmer" button
2. Enter farmer details (name, village, phone)
3. Enter first crop:
   - Crop Type: "Cotton"
   - Acres: "5.0"
4. Click "+ Add Crop" to add more
5. Enter second crop:
   - Crop Type: "Wheat"
   - Acres: "3.5"
6. Click "Register Farmer"

### Editing a Farmer
1. Click menu (⋮) on farmer card
2. Select "Edit"
3. Modify existing crops or add/remove crops
4. Click "Save Changes"

### Viewing Farmer Information
Farmer cards display:
- Farmer name and avatar
- Village location
- Phone number
- All crop types: "Cotton, Wheat, Paddy"
- Total land area: "10.5 acres"

## Technical Benefits

1. **Data Granularity**: Track individual crop types and areas separately
2. **Flexible Storage**: JSONB allows any number of crops without schema changes
3. **Efficient Queries**: GIN indexes enable fast JSONB searches
4. **Backward Compatible**: Existing data automatically migrated
5. **Type Safety**: CropEntry class ensures proper data structure
6. **UI Simplicity**: Dynamic form adapts to any number of crops

## Files Modified

1. ✅ `lib/services/farmer_service.dart` - Data model and CRUD operations
2. ✅ `lib/screens/rae/farmer_list_screen.dart` - Registration UI
3. ✅ `lib/screens/dashboard/rae_dashboard.dart` - Stats calculation
4. ✅ `SETUP_FARMERS_TABLE.sql` - Database schema and migration

## Next Steps

1. **Run Database Migration:**
   - Open Supabase SQL Editor
   - Execute `SETUP_FARMERS_TABLE.sql`
   - Verify migration with provided queries

2. **Test the Feature:**
   - Register a new farmer with multiple crops
   - Edit an existing farmer
   - Verify dashboard stats show correct totals
   - Check that realtime updates work

3. **Optional Cleanup:**
   - After confirming data integrity, remove old crop_type/land_area columns
   - Update any reports or analytics to use new crops format

## Troubleshooting

### Issue: Old data not appearing
- Run the migration script - it auto-converts existing data
- Check: `SELECT * FROM farmers WHERE crops = '[]'::jsonb;`
- If found, re-run migration section of SQL script

### Issue: Stats not updating
- Ensure realtime is enabled: Check output of realtime verification query
- Restart app to reinitialize stream subscription

### Issue: Form validation errors
- Each crop must have both type and land area filled
- Land area must be a valid number
- At least one crop is required
