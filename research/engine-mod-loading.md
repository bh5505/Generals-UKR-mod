# C&C Generals: Zero Hour — Open-Source Engine: Mod Loading Research

Repo: `C:\Users\libby\AppData\Local\Temp\opencode\ggc` (TheSuperHackers/GeneralsGameCode)

Layout note: the build has three source trees. `Core\` holds the unified engine code (file
system, INI, text, GUI window manager, ThingTemplate, modules). `GeneralsMD\Code\` is the
**Zero Hour** main build (its own `GameEngine.cpp`, `GlobalData.cpp`, `WinMain.cpp`, ZH-specific
menus). `Generals\Code\` is the Generals 1 build. `CMakeLists.txt` (top level) confirms the ZH
target is `GeneralsMD` (`add_subdirectory(GeneralsMD)` under `RTS_BUILD_ZEROHOUR`). All line
numbers below refer to files as of the cloned revision.

---

## 1. MOD DIRECTORY BEHAVIOR (`loadMods`)

### 1.1 Where mods are loaded, and when

`GeneralsMD\Code\GameEngine\Source\Common\GameEngine.cpp` — `GameEngine::init()` sequence
(`Generals\Code\GameEngine\Source\Common\GameEngine.cpp` is identical, loadMods at line 395):

```cpp
419: 		initSubsystem(TheLocalFileSystem, "TheLocalFileSystem", createLocalFileSystem(), nullptr);
...
429: 		initSubsystem(TheArchiveFileSystem, "TheArchiveFileSystem", createArchiveFileSystem(), nullptr); // this MUST come after TheLocalFileSystem creation
...
439: 		initSubsystem(TheWritableGlobalData, "TheWritableGlobalData", TheWritableGlobalData, &xferCRC, "Data\\INI\\Default\\GameData", "Data\\INI\\GameData");
440: 		TheWritableGlobalData->parseCustomDefinition();
...
456: 		// special-case: parse command-line parameters after loading global data
457: 		CommandLine::parseCommandLineForEngineInit();
458:
459: 		TheArchiveFileSystem->loadMods();
```

So: base archives are registered during `TheArchiveFileSystem->init()` (step 429, which calls
`BIGFileSystem::init()`), **then** the command line (`-mod`) is parsed (457, in the
`paramsForEngineInit` table — `CommandLine.cpp:1212` `{ "-mod", parseMod }`), **then** `loadMods()`
runs (459). Everything that is loaded afterwards (GameText, INIs, PlayerTemplates, ...) sees the
mod entries first.

### 1.2 `loadMods()` itself

`Core\GameEngine\Source\Common\System\BIGFileSystem.cpp`:

```cpp
266: void BIGFileSystem::loadMods()
267: {
268: 	if (TheGlobalData->m_modBIG.isNotEmpty())
269: 	{
270: 		ArchiveFile *archiveFile = openArchiveFile(TheGlobalData->m_modBIG.str());
271:
272: 		if (archiveFile != nullptr) {
273: 			DEBUG_LOG(("BIGFileSystem::loadMods - loading %s into the directory tree.", TheGlobalData->m_modBIG.str()));
274: 			loadIntoDirectoryTree(archiveFile, TRUE);
275: 			m_archiveFileMap[TheGlobalData->m_modBIG] = archiveFile;
...
282: 	}
283:
284: 	if (TheGlobalData->m_modDir.isNotEmpty())
285: 	{
286: 		MAYBE_UNUSED Bool ret = loadArchiveFilesFromDirectory(TheGlobalData->m_modDir, "*.big", TRUE);
287: 		(void)ret;
288: 		DEBUG_ASSERTLOG(ret, ("loadArchiveFilesFromDirectory(%s) returned FALSE!", TheGlobalData->m_modDir.str()));
289: 	}
290: }
```

**Answers:**

- **Yes, ALL `*.big` files in `m_modDir` are loaded** — `loadArchiveFilesFromDirectory(dir, "*.big", TRUE)`.
- **Recursively, not flat.** `loadArchiveFilesFromDirectory` (same file):

```cpp
232: Bool BIGFileSystem::loadArchiveFilesFromDirectory(AsciiString dir, AsciiString fileMask, Bool overwrite) {
233:
234: 	FilenameList filenameList;
235: 	TheLocalFileSystem->getFileListInDirectory(dir, "", fileMask, filenameList, TRUE);
```

The last argument `TRUE` = `searchSubdirectories`. The two implementations both recurse:

`Core\GameEngineDevice\Source\Win32Device\Common\Win32LocalFileSystem.cpp:152-168`:
```cpp
152: 	if (searchSubdirectories) {
153: 		AsciiString subdirsearch = directory;
154: 		subdirsearch.concat("*.");
155: 		fileHandle = FindFirstFile(subdirsearch.str(), &findData);
...
167: 					// recursively add files in subdirectories if required.
168: 					getFileListInDirectory(tempsearchstr, originalDirectory, searchName, filenameList, searchSubdirectories);
```

`Core\GameEngineDevice\Source\StdDevice\Common\StdLocalFileSystem.cpp:248-264` does the same with
`std::filesystem::directory_iterator` and a recursive call.

- **Order: case-insensitive lexicographic (alphabetical) by path.** The list is a
  `std::set` — `Core\GameEngine\Include\Common\FileSystem.h:66-75`:

```cpp
66: // Orders file names case insensitive.
67: // TheSuperHackers @tweak Also orders file names path separator insensitive,
68: // so that the kind and number of path separators make no difference.
69: struct FilenameLess
70: {
71: 	bool operator()(const AsciiString& a, const AsciiString& b) const;
72: };
73:
74: typedef std::set<AsciiString, FilenameLess> FilenameList;
```

So within a mod dir, `A.big` loads before `B.big`, etc. (subdirectory files sort by full
relative path). **The later-processed .big shadows the earlier one** for any file present in
both (see 1.3), i.e. alphabetically-later files win.

- There is one ZH-specific skip in that loop (`BIGFileSystem.cpp:240-248`): a duplicate
  `Data\INI\INIZH.big` is skipped (EA App/Origin double-install bugfix) — irrelevant to a mod
  dir, but it's the only per-file filter.

### 1.3 Shadowing semantics — per-file, mod first

The directory tree stores, per (directory, leaf file name), a **multimap** of
`file name -> ArchiveFile*`:

`Core\GameEngine\Include\Common\ArchiveFileSystem.h:88,96`:
```cpp
88: typedef std::multimap<AsciiString, ArchiveFile *> ArchivedFileLocationMap; // Archived file name to archive data
...
96: 	ArchivedFileLocationMap		m_files; // Contained files
```

`loadIntoDirectoryTree` (`Core\GameEngine\Source\Common\System\ArchiveFileSystem.cpp:118-169`) —
the overwrite flag decides where in the multimap the entry goes:

```cpp
157: 		ArchivedFileLocationMap::iterator fileIt;
158: 		if (overwrite)
159: 		{
160: 			// When overwriting, try place the new value at the beginning of the key list.
161: 			fileIt = dirInfo->m_files.find(token);
162: 		}
163: 		else
164: 		{
165: 			// Append to the end of the key list.
166: 			fileIt = dirInfo->m_files.end();
167: 		}
168:
169: 		dirInfo->m_files.insert(fileIt, std::make_pair(token, archiveFile));
```

- Base archives are loaded with `overwrite = FALSE` (default):
  `BIGFileSystem.cpp:89` `loadArchiveFilesFromDirectory("", "*.big");` and
  `BIGFileSystem.cpp:98` `loadArchiveFilesFromDirectory(installPath, "*.big");`
  (the ZH-standalone extra load of the original Generals install dir, whose path comes from the
  registry via `GetStringFromGeneralsRegistry("", "InstallPath", ...)` at `BIGFileSystem.cpp:93-94`).
- Mod archives are loaded with `overwrite = TRUE` (`loadMods`, lines 274/286), so each file they
  contain is inserted **before** any existing entry for the same path.

Lookup takes the **first** entry of the multimap range
(`ArchiveFileSystem.cpp:292-305` `getArchiveFile` → `stl::get_range(..., instance /*=0*/)`):

`Dependencies\Utility\Utility\STLUtils.h:126-135`:
```cpp
127: range<std::multimap<Key, Val, Pr, Alloc>/**/> get_range(std::multimap<Key, Val, Pr, Alloc>& mm, const Key& key, ptrdiff_t n = 0)
...
132: 	const std::pair<Iter, Iter> pair = mm.equal_range(key);
133: 	const Iter it = advance_in_range(pair.first, pair.second, n);
134: 	return range<Multimap>(it, pair.second);
```

`std::multimap` preserves insertion order for equal keys, `n=0` = first inserted = the
**last-loaded archive containing that file**.

**Therefore:**
- Shadowing is **per file (per full relative path, case-insensitive)**, not per archive. A file
  that exists in a mod .big is served from the mod .big; a file that does **not** exist in any
  mod .big falls through to the base .big. No per-archive "first hit wins" whole-archive
  behavior.
- **Mod is effectively before base**: all mod .big entries sit ahead of the base entries in the
  lookup order.
- Among mod .big files: the one loaded later (alphabetically later path) shadows the earlier one.
- `m_modBIG` (a single file) is loaded first, `m_modDir` after — so a mod-dir file shadows a
  `-mod <file>` entry for the same path (they're processed in that order in `loadMods`).

The DEBUG_LOG strings inside `loadIntoDirectoryTree` (`ArchiveFileSystem.cpp:184-199`) also
describe the semantics in words: "adding file %s, archived in %s, overwriting same file in %s"
(overwrite case) vs "…overwritten by same file in %s" (append case).

Note the path keying: only the **leaf** filename is the map key (`token`, the last path
component; `loadIntoDirectoryTree` walks directory tokens into nested `ArchivedDirectoryInfo`
nodes, all lower-cased — `tokenizer.toLower()` at line 134). So shadowing is per directory +
leaf name, case-insensitive.

---

## 2. `getUserData` PATH (`getPath_UserData`)

`GeneralsMD\Code\GameEngine\Include\Common\GlobalData.h:580`:
```cpp
580:   const AsciiString &getPath_UserData() const { return m_userDataDir; }
```

Set once in the constructor, from the **registry** (ZH build):

`GeneralsMD\Code\GameEngine\Source\Common\GlobalData.cpp:1049-1052`:
```cpp
1049: 	// Set user data directory based on registry settings instead of INI parameters.
1050: 	// This allows us to localize the leaf name.
1051: 	m_userDataDir = BuildUserDataPathFromRegistry();
1052: 	CreateDirectory(m_userDataDir.str(), nullptr);
```

`GeneralsMD\Code\GameEngine\Source\Common\GlobalData.cpp:1340-1396`:
```cpp
1340: AsciiString GlobalData::BuildUserDataPathFromRegistry()
...
1361: 	if (pSHGetKnownFolderPath) {
1362: 		PWSTR pszPath = nullptr;
1363: 		HRESULT hr = pSHGetKnownFolderPath(FOLDERID_Documents, KF_FLAG_DEFAULT, nullptr, &pszPath);
...
1377: 	if (!myDocumentsDirectory.isEmpty()) {
1378: 		// Now build the full path string
1379: 		if (!myDocumentsDirectory.endsWith("\\"))
1380: 			myDocumentsDirectory.concat('\\');
1381:
1382: 		AsciiString leafName;
1383: 		if (!GetStringFromRegistry("", "UserDataLeafName", leafName))
1384: 		{
1385: 			// Use something, anything
1386: 			// [MH] had to remove this, otherwise mapcache build step won't run... DEBUG_CRASH( ( "Could not find registry key UserDataLeafName; defaulting to \"Command and Conquer Generals Zero Hour Data\" " ) );
1387: 			leafName = "Command and Conquer Generals Zero Hour Data";
1388: 		}
1389:
1390: 		myDocumentsDirectory.concat(leafName);
1391: 		if (!myDocumentsDirectory.endsWith("\\"))
1392: 			myDocumentsDirectory.concat('\\');
1393: 	}
1394:
1395: 	return myDocumentsDirectory;
```

Registry root used by `GetStringFromRegistry("")` —
`GeneralsMD\Code\GameEngine\Source\Common\System\registry.cpp:132-148`:
```cpp
132: Bool GetStringFromRegistry(AsciiString path, AsciiString key, AsciiString& val)
133: {
134: #if RTS_GENERALS
135: 	AsciiString fullPath = "SOFTWARE\\Electronic Arts\\EA Games\\Generals";
136: #elif RTS_ZEROHOUR
137: 	AsciiString fullPath = "SOFTWARE\\Electronic Arts\\EA Games\\Command and Conquer Generals Zero Hour";
138: #endif
...
142: 	if (getStringFromRegistry(HKEY_CURRENT_USER, fullPath.str(), key.str(), val))
143: 	{
144: 		return TRUE;
145: 	}
146:
147: 	return getStringFromRegistry(HKEY_LOCAL_MACHINE, fullPath.str(), key.str(), val);
148: }
```

**So on a standard Windows ZH install:**
`<SHGetKnownFolderPath(FOLDERID_Documents)>\Command and Conquer Generals Zero Hour Data\`
(i.e. `C:\Users\<user>\Documents\Command and Conquer Generals Zero Hour Data\`), because the
installer writes `UserDataLeafName = "Command and Conquer Generals Zero Hour Data"` under
`HKCU\SOFTWARE\Electronic Arts\EA Games\Command and Conquer Generals Zero Hour` (falling back to
HKLM; the code's hardcoded fallback is the same string, `GlobalData.cpp:1387`). A trailing
backslash is always appended.

- **Steam vs EA App/Origin:** there is **no Steam/EA branching in the code** — it just reads
  that registry key. Steam and EA installs both create the same key/value, so the result is the
  same Documents-based path on all of them. (The known-folder API is used precisely so OneDrive /
  folder redirection is honored — comment at `GlobalData.cpp:1354-1356`.)
- Generals 1 build differs: leaf name comes from an INI field, `Generals\Code\GameEngine\Source\Common\GlobalData.cpp:96`
  (`{ "UserDataLeafName", INI::parseQuotedAsciiString, ... }` parsed from GameData INI) and
  `BuildUserDataPathFromIni()` (line 1335, same Documents-folder logic, line 1377).

**Generals.dat / Generals.par:**
- `Generals.dat` is **only ever written, never read**, by a legacy license tool:
  `Core\Tools\Launcher\DatGen\DatGen.cpp` builds a passkey from drive serial + game serial
  (registry `...\ergc` key) + Windows ProductID, Blowfish-encrypts the text
  `Play the "Command & Conquer: Generals" Multiplayer Test.` and writes it to
  `<installPath>\Generals.dat` (lines 32-190, especially 180-189):
  ```cpp
  180: 	strcat((char *)installPath, "\\Generals.dat");
  ...
  184: 	FILE *fp = fopen((char *)installPath, "wb");
  185: 	if (fp)
  186: 	{
  187: 		fwrite(cypherText, textLen, 1, fp);
  ```
  Nothing in the game code opens `Generals.dat` (repo-wide search: only this writer). It's the
  legacy EA/IGN multiplayer-test license blob; the open-source engine ignores it.
- `Generals.par` is **referenced nowhere** in the code (searched `.par` as a file extension
  across the repo: no hits). It is an EA installer/legacy artifact; the engine does not read it.
  (Stated explicitly because it's ambiguous from the source alone — it simply has no code path.)

Relevance to mods: `parseMod` (below) resolves **relative** `-mod` paths against exactly this
directory, so `GeneralsMD.exe -mod MyMod` looks in
`<Documents>\Command and Conquer Generals Zero Hour Data\MyMod\` (or `...\MyMod\MyMod.big`).

`Core\GameEngine\Source\Common\CommandLine.cpp:1087-1127` (parseMod, verbatim core):
```cpp
1091: 		AsciiString modPath = args[1];
1092: 		if (strchr(modPath.str(), ':') || modPath.startsWith("/") || modPath.startsWith("\\"))
1093: 		{
1094: 			// full path passed in.  Don't append base path.
1095: 		}
1096: 		else
1097: 		{
1098: 			modPath.format("%s%s", TheGlobalData->getPath_UserData().str(), args[1]);
1099: 		}
...
1116: 		if (statBuf.st_mode & _S_IFDIR)
1117: 		{
1118: 			if (!modPath.endsWith("\\") && !modPath.endsWith("/"))
1119: 				modPath.concat('\\');
1120: 			DEBUG_LOG(("Mod dir is '%s'.", modPath.str()));
1121: 			TheWritableGlobalData->m_modDir = modPath;
1122: 		}
1123: 		else
1124: 		{
1125: 			DEBUG_LOG(("Mod file is '%s'.", modPath.str()));
1126: 			TheWritableGlobalData->m_modBIG = modPath;
1127: 		}
```

---

## 3. LOOSE FILES

**Yes — loose files on disk take PRIORITY over archive files.** There is no multi-entry search
path list for normal files; the facade tries local disk (relative to the **current working
directory**) first, then the archives:

`Core\GameEngine\Source\Common\System\FileSystem.cpp:207-257`:
```cpp
207: File*		FileSystem::openFile( const Char *filename, Int access, size_t bufferSize, FileInstance instance )
...
217: 	if ( TheLocalFileSystem != nullptr )
218: 	{
...
226: 		else
227: 		{
228: 			file = TheLocalFileSystem->openFile( filename, access, bufferSize );
...
250: 	if ( (TheArchiveFileSystem != nullptr) && (file == nullptr) )
251: 	{
252: 		// TheSuperHackers @todo Pass 'access' here?
253: 		file = TheArchiveFileSystem->openFile( filename, 0, instance );
254: 	}
255:
256: 	return file;
257: }
```

`doesFileExist` has the same local-first order (`FileSystem.cpp:285-311`).

So a loose file at `<CWD>\Data\INI\Foo.ini` (or any path the code asks for, e.g.
`Data\English\Generals.csf`, `Menus\ChallengeMenu.wnd`) **overrides** every .big, mod .big
included. The mod .big only overrides the *base* .big.

What the "search path" effectively is:
1. **Local disk, CWD-relative** — the CWD at launch (normally the exe's folder; there are new
   `-setCwd`/`-useCwd` options, `CommandLine.cpp:1196-1197` and
   `Core\GameEngine\Source\Common\CommandLine.cpp:461-476`, implemented via
   `Core\GameEngine\Source\Common\WorkingDirectory.cpp`).
2. **Archives**: all `*.big` found under CWD (recursively, at engine init,
   `BIGFileSystem.cpp:89`), plus (ZH standalone only) all `*.big` under the original Generals
   install dir from registry `InstallPath` (`BIGFileSystem.cpp:91-99`), plus mod .big files
   (`loadMods`, see Q1) — resolved per-file with mod-first shadowing (see Q1).

`getFileListInDirectory` (used by INI loading) enumerates local + archives too:
`FileSystem.cpp:326-331`:
```cpp
326: void FileSystem::getFileListInDirectory(const AsciiString& directory, const AsciiString& searchName, FilenameList &filenameList, Bool searchSubdirectories) const
327: {
...
329: 	TheLocalFileSystem->getFileListInDirectory(AsciiString::TheEmptyString, directory, searchName, filenameList, searchSubdirectories);
330: 	TheArchiveFileSystem->getFileListInDirectory(AsciiString::TheEmptyString, directory, searchName, filenameList, searchSubdirectories);
331: }
```

INI loading specifics (`Core\GameEngine\Source\Common\INI\INI.cpp:234-271`): all `*.ini` in a
dir (and subdirs if flagged) are loaded **in sorted order**, files in the current dir before
subdir files; `INI_LOAD_OVERWRITE` lets later files override earlier keys. The engine loads the
base set from `Data\INI\Default\...` and then overrides from `Data\INI\...`
(`GameEngine.cpp:439, 472-475`), so loose or mod-archive `Data\INI\*.ini` files override the
shipped INIs.

Special case — **art files only** (`.w3d/.tga/.dds`) get extra fallback paths
(`GeneralsMD\Code\GameEngineDevice\Source\W3DDevice\GameClient\W3DFileSystem.cpp:160-315`,
`GameFileClass::Set_Name`): first `Data\<language>\Art\W3D|Textures\` (localization folders),
then `Art/W3D|Textures/` (constants `W3D_DIR_PATH`/`TGA_DIR_PATH`, `FileSystem.h:84-86`), then
user-data `<userData>W3D\`/`<userData>Textures\` (`USER_W3D_DIR_PATH`/`USER_TGA_DIR_PATH`,
`FileSystem.h:88-89`), then the map-preview dir (line 303-315). Each step still goes through
`TheFileSystem->doesFileExist`, i.e. local-disk-first within each path.

---

## 4. STRING TABLES (.csf)

### 4.1 Which file is loaded

`GeneralsMD\Code\Main\WinMain.cpp:79-80`:
```cpp
79: const Char *g_strFile = "data\\Generals.str";
80: const Char *g_csfFile = "data\\%s\\Generals.csf";
```
`%s` is the registry language (`registry.cpp:168-181` `GetRegistryLanguage()`, key `Language`,
default `"english"`), so the file is `Data\English\Generals.csf`, opened **through
TheFileSystem** (local CWD first, then archives — see Q3).

`Core\GameEngine\Source\GameClient\GameText.cpp:287-320` (`GameTextManager::init`):
```cpp
289: 	AsciiString csfFile;
290: 	csfFile.format(g_csfFile, GetRegistryLanguage().str());
...
309: 	if ( m_useStringFile && getStringCount( g_strFile, m_textCount ) )
310: 	{
311: 		format = STRING_FILE;
312: 	}
313: 	else if ( getCSFInfo ( csfFile.str() ) )
314: 	{
315: 		format = CSF_FILE;
316: 	}
```
`m_useStringFile` is `TRUE` by default in release builds too (ctor, lines 252-258:
`#else m_useStringFile(TRUE)`), so the plain-text `data\Generals.str` wins **if present**
(retail installs don't ship it, so the .csf is used; `-UseCSF` flag,
`CommandLine.cpp:178-181`, forces CSF in debug builds).

**Timing:** `TheGameText` is initialized at `GameEngine.cpp:489` (ZH build) — **after**
`loadMods()` (line 459). So a mod .big containing `Data\English\generals.csf` **does** replace
the string table: it sits at the front of the archive lookup (Q1), and `TheFileSystem->openFile`
finds it. (A loose `Data\English\Generals.csf` in the CWD would win over even the mod .big.)

### 4.2 .csf binary format (from the reader)

`GameText.cpp:76-80`:
```cpp
76: #define CSF_ID ( ('C'<<24) | ('S'<<16) | ('F'<<8) | (' ') )
77: #define CSF_LABEL ( ('L'<<24) | ('B'<<16) | ('L'<<8) | (' ') )
78: #define CSF_STRING ( ('S'<<24) | ('T'<<16) | ('R'<<8) | (' ') )
79: #define CSF_STRINGWITHWAVE ( ('S'<<24) | ('T'<<16) | ('R'<<8) | ('W') )
80: #define CSF_VERSION 3
```

Header (24 bytes; the struct is read raw, so native little-endian `Int32`s — note the magic
integer 0x43534620 appears in the file as the byte sequence `20 46 53 43`, i.e. `" FSC"`):

```cpp
110: struct CSFHeader
111: {
112: 	Int id;
113: 	Int version;
114: 	Int num_labels;
115: 	Int num_strings;
116: 	Int skip;
117: 	Int langid;
118:
119: };
```

Record loop — `GameText.cpp:882-1002` (`parseCSF`), verbatim essentials:
```cpp
898: 	if (  file->read ( &header, sizeof ( CSFHeader)) != sizeof ( CSFHeader) )
...
903: 	while( file->read ( &id, sizeof (id)) == sizeof ( id) )
904: 	{
...
908: 		if ( id != CSF_LABEL )
909: 		{
910: 			goto quit;
911: 		}
912:
913: 		file->read ( &num_strings, sizeof ( Int ));
914:
915: 		file->read ( &len, sizeof ( Int ) );
916:
917: 		if ( len )
918: 		{
919: 			file->read ( m_buffer, len );
920: 		}
...
924: 		m_stringInfo[listCount].label = m_buffer;
...
934: 		while ( num < num_strings )
935: 		{
936: 		 	file->read ( &id, sizeof ( Int ) );
937:
938: 			if ( id != CSF_STRING && id != CSF_STRINGWITHWAVE )
...
943: 		 	file->read ( &len, sizeof ( Int ) );
944:
945: 			if ( len )
946: 			{
947: 				file->read ( m_tbuffer, len*sizeof(WideChar) );
948: 			}
949:
950: 			if ( num == 0 )
951: 			{
952: 				// only use the first string found
953: 				m_tbuffer[len] = 0;
954:
955: 				{
956: 					WideChar *ptr;
957:
958: 					ptr = m_tbuffer;
959:
960: 					while ( *ptr )
961: 					{
962: 						*ptr = ~*ptr;
963: 						ptr++;
964: 					}
965: 				}
966:
967: 				stripSpaces ( m_tbuffer );
968: 				m_stringInfo[listCount].text = m_tbuffer;
969: 			}
970:
971: 			if ( id == CSF_STRINGWITHWAVE )
972: 			{
973: 			 	file->read ( &len, sizeof ( Int ) );
974: 				if ( len )
975: 				{
976: 					file->read ( m_buffer, len );
977: 				}
978: 				m_buffer[len] = 0;
979:
980: 				if ( num == 0 && len )
981: 				{
982: 					// only use the first string found
983: 					m_stringInfo[listCount].speech = m_buffer;
984: 				}
...
988: 			num++;
989: 		}
990:
991: 		listCount++;
```

Layout summary:
```
CSFHeader (6 x int32 LE): id=0x43534620, version (>=2 => langid valid; retail=3),
        num_labels (drives table size, getCSFInfo line 856: m_textCount = header.num_labels),
        num_strings, skip, langid
then, per label:
  int32 id = 0x4C424C20 (CSF_LABEL)
  int32 num_strings   (number of string variants for this label)
  int32 len, then len bytes of label (ASCII, e.g. "GUI:Play")
  num_strings times:
    int32 id = 0x53545220 (CSF_STRING) or 0x53545257 (CSF_STRINGWITHWAVE)
    int32 len, then len *WIDE* chars of UTF-16LE text
      ** each 16-bit char is stored bit-inverted (~char); reader un-inverts (line 962) **
    (if CSF_STRINGWITHWAVE:) int32 len, then len ASCII bytes of speech/wav filename
The reader only consumes the FIRST variant (num==0) for text and wave.
```

**Can we add new string entries by repacking?** Yes — technically. The reader imposes no
hash/signature beyond the magic; it allocates `m_stringInfo[header.num_labels]` and builds a
sorted lookup from whatever entries exist (`GameText.cpp:329-367`, qsort at 367). So a
repacked CSF with more labels (and `num_labels`/`num_strings` updated, correct bit-inverted
UTF-16) works for *reading*. Caveats:
- The .csf must be shipped where the engine looks — `Data\English\Generals.csf` inside a mod
  .big (or loose in CWD). It's read exactly once at `TheGameText` init.
- Any label the game fetches that is missing falls into the "missing strings" list
  (`fetchOrSubstitute` / `ENABLE_GAMETEXT_SUBSTITUTES`, `GameDefines.h:160`), so adding labels
  is safe; existing labels must keep their names.
- There is no CSF *writer* in this repo (only the reader and the tools' `g_csfFile` usage), so
  repacking must be done with an external tool that matches the format above (bit-inverted
  UTF-16, LE ints, magic order `20 46 53 43` in the file).

---

## 5. GENERAL SELECTION ROSTER

Short answer: **there is no per-side general-selection screen in the client C++ code.** The only
"general selection" screen is the **Generals Challenge** menu, and it is data-driven with a
**hard 12-slot cap that is tied to the compiled UI file** (`ChallengeMenu.wnd`, shipped in the
retail Gensec .big). The multiplayer/skirmish side dropdown is fully data-driven from
PlayerTemplates. Details:

### 5.1 The Challenge "choose your general" screen

Roster data: `Core\GameEngine\Include\GameClient\ChallengeGenerals.h:38-39`:
```cpp
38: //static const Int NUM_GENERALS = 12;  // ChallengeMenu.wnd dependent
39: #define NUM_GENERALS (12)
```
(`m_position[ NUM_GENERALS ]`, line 124 — fixed 12 `GeneralPersona` slots.)

Loaded from INI: `Core\GameEngine\Source\GameClient\GUI\ChallengeGenerals.cpp:55-59`:
```cpp
55: void ChallengeGenerals::init()
56: {
57: 	INI ini;
58: 	ini.loadFileDirectory( "Data\\INI\\ChallengeMode", INI_LOAD_OVERWRITE, nullptr );
59: }
```
with fixed slots `GeneralPersona0..GeneralPersona11`
(`ChallengeGenerals.cpp:99-114`), each persona having fields incl. `StartsEnabled`,
`PlayerTemplate` (the PlayerTemplate name), `BioNameString`, portraits, sounds, `Campaign`
(`parseGeneralPersona`, lines 62-96). Registered as INI tag `ChallengeGenerals`
(`Core\GameEngine\Source\Common\INI\INI.cpp:101`).

The deciding code — which button shows which general, `ChallengeMenu.cpp`
(`Core\GameEngine\Source\GameClient\GUI\GUICallbacks\Menus\ChallengeMenu.cpp:143-169`):
```cpp
143: void setEnabledButtons()
144: {
145: 	for (Int i = 0; i < NUM_GENERALS; i++)
146: 	{
147: 		const GeneralPersona* generals = TheChallengeGenerals->getChallengeGenerals();
148: 		buttonGeneralPosition[i]->winEnable(generals[i].isStartingEnabled());
149: 		buttonGeneralPosition[i]->winHide(! generals[i].isStartingEnabled());
150:
151: 		Int templateNum = ThePlayerTemplateStore->getTemplateNumByName(generals[i].getPlayerTemplateName());
152: 		const PlayerTemplate *playerTemplate = ThePlayerTemplateStore->getNthPlayerTemplate(templateNum);
153: 		if (playerTemplate)
154: 		{
155: 			const Image *enabledImage = TheMappedImageCollection->findImageByName( playerTemplate->getMedallionNormal() );
...
```
Button windows are looked up from the **compiled layout file** by fixed names
(`ChallengeMenu.cpp:362-372`):
```cpp
362: 	AsciiString strButtonName;
363: 	for (Int i = 0; i < NUM_GENERALS; i++)
364: 	{
365: 		strButtonName.format("ChallengeMenu.wnd:GeneralPosition%d", i);
366: 		buttonGeneralPositionID[i] = TheNameKeyGenerator->nameToKey( strButtonName );
367: 		buttonGeneralPosition[i] = TheWindowManager->winGetWindowFromId( parentMenu, buttonGeneralPositionID[i] );
368: 		DEBUG_ASSERTCRASH(buttonGeneralPosition[i], ("Could not find the ButtonGeneralPosition[%d]",i ));
```

So for the Challenge screen: **roster = `Data\INI\ChallengeMode` (moddable, incl. via mod .big)
× 12 fixed UI buttons in `ChallengeMenu.wnd` (compiled UI, moddable only by repacking the
whole layout file with the same window names)**. Adding a 13th general is impossible without a
code change; swapping/reassigning a slot is pure INI.

### 5.2 Multiplayer/skirmish "side" dropdown

`GeneralsMD\Code\GameEngine\Source\GameNetwork\GUIUtil.cpp:234-278`
(`PopulatePlayerTemplateComboBox`, used by all game-setup screens):
```cpp
236: 	Int numPlayerTemplates = ThePlayerTemplateStore->getPlayerTemplateCount();
...
247: 	for (Int c=0; c<numPlayerTemplates; ++c)
248: 	{
249: 		const PlayerTemplate *fac = ThePlayerTemplateStore->getNthPlayerTemplate(c);
250: 		if (!fac)
251: 			continue;
252:
253: 		if (fac->getStartingBuilding().isEmpty())
254: 			continue;
255:
256: 		if ( myGame->oldFactionsOnly() && !fac->isOldFaction() )
257: 		  continue;
258:
259: 		// Prevent players from selecting the disabled Generals for use.
260: 		// This is also enforced at game loading (GameLogic.cpp and UserPreferences.cpp).
261: 		// @todo: unlock these when something rad happens
262: 		Bool disallowLockedGenerals = TRUE;
263: 		const GeneralPersona *general = TheChallengeGenerals->getGeneralByTemplateName(fac->getName());
264: 		Bool startsLocked = general ? !general->isStartingEnabled() : FALSE;
265: 		if (disallowLockedGenerals && startsLocked)
266: 			continue;
267:
268:
269: 		AsciiString side;
270: 		side.format("SIDE:%s", fac->getSide().str());
271: 		if (seenSides.find(side) != seenSides.end())
272: 			continue;
273:
274: 		seenSides.insert(side);
275:
276: 		newIndex = GadgetComboBoxAddEntry(comboArray[comboBox], TheGameText->fetch(side), def->getColor());
277: 		GadgetComboBoxSetItemData(comboArray[comboBox], newIndex, (void *)c);
278: 	}
```
This is **entirely driven by PlayerTemplates** (`Data\INI\PlayerTemplate\*.ini`): one combo
entry per *unique `Side` value* (display string `SIDE:<side>` from the string table), first
template with that side wins the slot data; templates without `StartingBuilding` are skipped;
generals whose ChallengeMode persona has `StartsEnabled=FALSE` are skipped (same check at game
load: `GameLogic.cpp:724-734` and `GameLogic.cpp:2013-2023`, and
`UserPreferences.cpp:540`).

Consequences for "Ukraine + 3 generals":
- New PlayerTemplates appear automatically in the game-setup dropdown — but only **one entry per
  new `Side` value** (dedup at lines 269-274), so 3 templates sharing `Side=Ukraine` yield a
  single "Ukraine" option using the first one.
- To have the 3 generals individually selectable in the Challenge menu, they must occupy free
  `GeneralPersona0..11` slots in a modded `Data\INI\ChallengeMode` (max 12 total, incl. the 9
  existing).
- There is no compiled-UI dependency for the dropdown itself. The `GeneralImage` field
  (`PlayerTemplate.cpp:112`, `getGeneralImage()`) is used by the player-info popup
  (`PopupPlayerInfo.cpp:1071`), and `MedallionRegular/Hilite/Select` by the Challenge screen.

Hardcoded-name caveats (do NOT affect the dropdown, but exist):
- `PlayerTemplateStore::findPlayerTemplate` contains a legacy name-remap table for old Generals
  maps (`GeneralsMD\...\RTS\PlayerTemplate.cpp:305-329`, e.g. `FactionAmericaChooseAGeneral` →
  `FactionAmerica`).
- `WorldBuilder` tools have hardcoded faction lists (`playerlistdlg.cpp:876-888`) — editor-only.

---

## 6. SUPERWEAPON BUILDING — INI-DRIVEN, CONFIRMED

Yes: a superweapon is a **buildable ThingTemplate (object) with a behavior module of a class
derived from `SpecialPowerModule`**, declared in the object's INI block. No separate
"superweapon" object kind; it's object + module.

- Module registration by C++ class name —
  `GeneralsMD\Code\GameEngine\Include\Common\ModuleFactory.h:106-112`:
```cpp
106: 	void addModuleInternal( NewModuleProc proc, NewModuleDataProc dataproc, ModuleType type, const AsciiString& name, Int whichIntf );
107: 	#define addModule( classname )											\
108: 		addModuleInternal( classname::friend_newModuleInstance,  \
109: 											 classname::friend_newModuleData,			\
110: 											 classname::getModuleType(),		\
111: 											 AsciiString( #classname ),			\
112: 											 classname::getInterfaceMask())
```
  so the INI module name == class name. Concrete special-power modules registered in
  `GeneralsMD\Code\GameEngine\Source\Common\Thing\ModuleFactory.cpp` (excerpt):
```cpp
429: 	addModule( BaikonurLaunchPower );
...
444: 	addModule( SpecialAbilityUpdate );
445: 	addModule( MissileLauncherBuildingUpdate );
```
  (plus `OCLSpecialPower`, `SpyVisionSpecialPower`, `CashHackSpecialPower`, `DefectorSpecialPower`,
  `SpecialAbility`, `FireWeaponPower`, etc. in the same file / same directory —
  `GeneralsMD\Code\GameEngine\Source\GameLogic\Object\SpecialPower\*`).

- The base module's INI fields —
  `GeneralsMD\Code\GameEngine\Source\GameLogic\Object\SpecialPower\SpecialPowerModule.cpp:74-90`:
```cpp
78: 	static const FieldParse dataFieldParse[] =
79: 	{
80: 		{ "SpecialPowerTemplate",			INI::parseSpecialPowerTemplate, nullptr, offsetof( SpecialPowerModuleData, m_specialPowerTemplate ) },
81: 		{ "UpdateModuleStartsAttack", INI::parseBool,									nullptr, offsetof( SpecialPowerModuleData, m_updateModuleStartsAttack ) },
82: 		{ "StartsPaused",							INI::parseBool,							nullptr, offsetof( SpecialPowerModuleData, m_startsPaused ) },
83: 		{ "StartsReady",							INI::parseBool,							nullptr, offsetof( SpecialPowerModuleData, m_startsReady ) },
84: 		{ "InitiateSound",						INI::parseAudioEventRTS,				nullptr, offsetof( SpecialPowerModuleData, m_initiateSound ) },
85: 		{ "ScriptedSpecialPowerOnly", INI::parseBool,							nullptr, offsetof( SpecialPowerModuleData, m_scriptedSpecialPowerOnly ) },
86: 		{ nullptr, nullptr, nullptr, 0 }
87: 	};
```
  Subclasses add fields, e.g. `BaikonurLaunchPowerModuleData` adds `DetonationObject`
  (`BaikonurLaunchPower.cpp:65-70`), and its `doSpecialPowerAtLocation` spawns the
  detonation object (lines 101-121).

- ThingTemplate INI parsing of module sections —
  `Core\GameEngine\Source\Common\Thing\ThingTemplate.cpp:625`:
```cpp
625: 	ModuleData* data = TheModuleFactory->newModuleDataFromINI(ini, tokenStr, type, moduleTagStr);
```
  (i.e. inside an object INI block: `<ModuleClassName> <UniqueTag> { ... }`, module type
  resolved via `TheModuleFactory->findModuleInterfaceMask`, lines 565-574; special power
  interface mask = `MODULEINTERFACE_SPECIAL_POWER`, `SpecialPowerModule.h:107`.)

The concrete `SCUDLauncher` object itself lives in the retail INI data (`Data\INI\...`), which is
not in this repo (no INI data ships with the code), so its exact block can't be quoted from the
repo — but the pattern is: a `KINDOF_STRUCTURE` buildable with a `SpecialPower` module of one of
the registered classes (in the retail INI, SCUD-style powers use `SpecialAbility` /
`OCLSpecialPower` / `FireWeaponPower` family modules + a `SpecialPowerTemplate`).

---

## 7. Gensec.big / GensecZH.big and ".sec" UI FILES

Findings, with the ambiguity stated explicitly:

- **The strings "Gensec" and "generalsbzh" do not appear anywhere in the code**, except the
  texture preload name `sngensecpol.tga` (`GeneralsMD\Code\GameEngine\Source\GameClient\GameClient.cpp:1213`,
  `Generals\...GameClient.cpp:1162`). There is no code that loads a file by a `*.sec` mask —
  repo-wide searches for `*.sec`, `"sec"` loaders, `Section` in the GUI code find nothing.
- The GUI layout files the engine actually loads are **text window-definition files named
  `*.wnd`**, opened by exact name through TheFileSystem (so loose file or .big both work,
  local-first):
  - `Core\GameEngine\Source\GameClient\GUI\WindowLayout.cpp:189-206` —
    `WindowLayout::load` → `TheWindowManager->winCreateFromScript(filename, &info)`.
  - `Core\GameEngine\Source\GameClient\GUI\GameWindowManagerScript.cpp:2679-2698` —
    `winCreateLayout` "Load window(s) from a .wnd definition file"; the parser
    `winCreateFromScript` (lines 2733-2805) expects a text file:
    ```cpp
    2775: 	// read the file version
    2776: 	Int version;
    2777: 	inFile->read(nullptr, strlen("FILE_VERSION = "));
    2778: 	inFile->scanInt(version);
    ```
    and then `ENABLEDCOLOR/...`, layout block, `WINDOW` records, etc. The GUI editor tool
    confirms `.wnd` is the UI file type
    (`GeneralsMD\Code\Tools\GUIEdit\Source\GUIEdit.cpp:126,168` — file filter
    `"Window Files (*.wnd)\0*.wnd\0"`).
  - Callers pass explicit names, e.g. `ChallengeMenu.wnd` (ChallengeMenu.cpp:341+),
    `Menus/BlankWindow.wnd` (`Shell.cpp:577`), `GeneralsExpPoints.wnd`
    (`ControlBar.cpp:1095`), `"Window\\%s"` prefix when no path given
    (GameWindowManagerScript.cpp:2759-2762).
- **Interpretation (partly inferred, flagged as such):** in retail ZH the compiled UI ships in
  `Gensec.big` / `GensecZH.big`; the retail name/extension of those UI layout entries is
  reported to be `.sec` (e.g. `generalsbzh.sec`). From this repo alone I can only verify:
  (a) the engine loads UI layouts **only by the exact `.wnd` filenames hardcoded in the code**,
  (b) the format is the text `FILE_VERSION = N` window script parsed by
  `GameWindowManagerScript.cpp`, (c) there is no separate binary ".sec" parser in the source.
  If a retail `.big` actually stored `Menus/ChallengeMenu.sec`, this code would not open it —
  so either the retail archive entries are `.wnd` under those paths, or a pre-1.0/EA variant
  used `.sec` and the open-source code was re-targeted; the code as written requires `.wnd`
  names. **This is the one genuinely ambiguous point; the repo contains no .big/.sec data to
  disambiguate.** What is certain: to change the compiled UI (e.g. add buttons to
  ChallengeMenu) you must repack the layout file *under the exact name the code asks for*
  (e.g. `ChallengeMenu.wnd`) into a .big that is searched (base or mod), with the same window
  names (`ChallengeMenu.wnd:GeneralPosition0..11`), because lookups are by
  `NAMEKEY("file:window")`.

---

## Quick reference: mod-relevant load order (ZH build)

1. CWD set (launch dir; overridable via `-setCwd`/`-useCwd`).
2. `TheLocalFileSystem` created (GameEngine.cpp:419).
3. `TheArchiveFileSystem->init()` (429): all `*.big` under CWD (recursive, alphabetical,
   overwrite=FALSE), then all `*.big` under original-Generals registry `InstallPath` (ZH
   standalone, overwrite=FALSE).
4. `Data\INI\Default\GameData` + `Data\INI\GameData` INIs (439).
5. `parseCommandLineForEngineInit()` → `-mod` resolved against
   `Documents\Command and Conquer Generals Zero Hour Data\` (457).
6. `loadMods()` (459): `m_modBIG` then `m_modDir` — all `*.big` in the mod dir (recursive,
   alphabetical), overwrite=TRUE → each mod file shadows the base for that path only.
7. `TheGameText` init (489): reads `data\Generals.str` (if present) else
   `Data\<lang>\Generals.csf` via TheFileSystem → mod .big CSF wins.
8. PlayerTemplate store from `Data\INI\Default\PlayerTemplate` + `Data\INI\PlayerTemplate`
   (GameEngine.cpp:448), Water/Weather INIs (472-475), etc.
9. ChallengeMode INI when TheChallengeGenerals inits (ChallengeGenerals.cpp:55-59).
