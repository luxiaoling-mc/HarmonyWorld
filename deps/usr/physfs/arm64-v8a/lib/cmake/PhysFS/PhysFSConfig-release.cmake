#----------------------------------------------------------------
# Generated CMake target import file for configuration "Release".
#----------------------------------------------------------------

# Commands may need to know the format version.
set(CMAKE_IMPORT_FILE_VERSION 1)

# Import target "PhysFS::PhysFS-static" for configuration "Release"
set_property(TARGET PhysFS::PhysFS-static APPEND PROPERTY IMPORTED_CONFIGURATIONS RELEASE)
set_target_properties(PhysFS::PhysFS-static PROPERTIES
  IMPORTED_LINK_INTERFACE_LANGUAGES_RELEASE "C"
  IMPORTED_LOCATION_RELEASE "${_IMPORT_PREFIX}/lib/libphysfs.a"
  )

list(APPEND _cmake_import_check_targets PhysFS::PhysFS-static )
list(APPEND _cmake_import_check_files_for_PhysFS::PhysFS-static "${_IMPORT_PREFIX}/lib/libphysfs.a" )

# Import target "PhysFS::PhysFS" for configuration "Release"
set_property(TARGET PhysFS::PhysFS APPEND PROPERTY IMPORTED_CONFIGURATIONS RELEASE)
set_target_properties(PhysFS::PhysFS PROPERTIES
  IMPORTED_LOCATION_RELEASE "${_IMPORT_PREFIX}/lib/libphysfs.so.3.2.0"
  IMPORTED_SONAME_RELEASE "libphysfs.so.1"
  )

list(APPEND _cmake_import_check_targets PhysFS::PhysFS )
list(APPEND _cmake_import_check_files_for_PhysFS::PhysFS "${_IMPORT_PREFIX}/lib/libphysfs.so.3.2.0" )

# Import target "PhysFS::test_physfs" for configuration "Release"
set_property(TARGET PhysFS::test_physfs APPEND PROPERTY IMPORTED_CONFIGURATIONS RELEASE)
set_target_properties(PhysFS::test_physfs PROPERTIES
  IMPORTED_LOCATION_RELEASE "${_IMPORT_PREFIX}/bin/test_physfs"
  )

list(APPEND _cmake_import_check_targets PhysFS::test_physfs )
list(APPEND _cmake_import_check_files_for_PhysFS::test_physfs "${_IMPORT_PREFIX}/bin/test_physfs" )

# Commands beyond this point should not need to know the version.
set(CMAKE_IMPORT_FILE_VERSION)
