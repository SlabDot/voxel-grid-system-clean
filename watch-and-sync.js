// Auto-sync plugins to Roblox Studio
// Run: node watch-and-sync.js

const fs = require('fs');
const path = require('path');

const PLUGINS_FOLDER = path.join(process.env.LOCALAPPDATA, 'Roblox', 'Plugins');
const SOURCE_FOLDER = __dirname;

console.log('🔍 Watching:', SOURCE_FOLDER);
console.log('📦 Syncing to:', PLUGINS_FOLDER);
console.log('✅ Ready! Edit .lua files and they\'ll auto-sync to Studio.\n');

fs.watch(SOURCE_FOLDER, (eventType, filename) => {
    if (!filename || !filename.endsWith('.lua')) return;

    const srcFile = path.join(SOURCE_FOLDER, filename);
    const destFile = path.join(PLUGINS_FOLDER, filename);

    try {
        fs.copyFileSync(srcFile, destFile);
        console.log(`✅ Synced: ${filename}`);
    } catch (err) {
        console.error(`❌ Error syncing ${filename}:`, err.message);
    }
});
