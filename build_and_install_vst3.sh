#!/usr/bin/env zsh

# JC303 VST3 Build and Install Script for macOS
# This script builds the JC303 VST3 plugin, installs it to the system location,
# and removes macOS quarantine attributes

set -e  # Exit on error

# Colors for output (zsh compatible)
RED=$'\033[0;31m'
GREEN=$'\033[0;32m'
YELLOW=$'\033[1;33m'
NC=$'\033[0m' # No Color

# VST3 system installation path
VST3_INSTALL_PATH="/Library/Audio/Plug-Ins/VST3"

print "${GREEN}=== JC303 VST3 Build and Install Script ===${NC}"
print ""

# Check if we're in the right directory
if [[ ! -f "CMakeLists.txt" ]]; then
    print "${RED}Error: CMakeLists.txt not found. Please run this script from the JC303 project root directory.${NC}"
    exit 1
fi

# Function to completely clean all CMake caches and build artifacts
clean_all_cmake_caches() {
    print "${YELLOW}Cleaning all CMake caches and build artifacts...${NC}"
    
    # Remove build directory
    if [[ -d "build" ]]; then
        rm -rf build
        print "  ✓ Removed build directory"
    fi
    
    # Remove CLion cmake directories
    if [[ -d "cmake-build-debug" ]]; then
        rm -rf cmake-build-debug
        print "  ✓ Removed cmake-build-debug"
    fi
    
    if [[ -d "cmake-build-release" ]]; then
        rm -rf cmake-build-release
        print "  ✓ Removed cmake-build-release"
    fi
    
    # Remove any .idea cmake files that might conflict
    if [[ -d ".idea/cmake.xml" ]]; then
        rm -f .idea/cmake.xml
        print "  ✓ Removed .idea/cmake.xml"
    fi
    
    # Clean library caches that might have generator conflicts
    if [[ -d "lib/JUCE-Build" ]]; then
        rm -rf lib/JUCE-Build
        print "  ✓ Removed lib/JUCE-Build"
    fi
    
    if [[ -d "lib/JUCE-Subbuild" ]]; then
        rm -rf lib/JUCE-Subbuild
        print "  ✓ Removed lib/JUCE-Subbuild"
    fi
    
    # Remove any CMakeCache files in subdirectories
    find . -name "CMakeCache.txt" -type f -delete 2>/dev/null || true
    find . -name "CMakeFiles" -type d -exec rm -rf {} + 2>/dev/null || true
    
    print "${GREEN}✓ All CMake caches and build artifacts cleaned${NC}"
}

# Step 1: Clean all CMake caches to avoid generator conflicts
print "${YELLOW}Step 1: Cleaning all CMake caches to prevent conflicts...${NC}"
clean_all_cmake_caches
print ""

# Step 2: Configure CMake with explicit generator
print "${YELLOW}Step 2: Configuring CMake for Apple Silicon...${NC}"
print "Using Unix Makefiles generator to avoid IDE conflicts..."

cmake -B build \
    -G "Unix Makefiles" \
    -D CMAKE_OSX_ARCHITECTURES=arm64 \
    -D CMAKE_OSX_DEPLOYMENT_TARGET=12.0 \
    -D CMAKE_BUILD_TYPE=Release

if [[ $? -eq 0 ]]; then
    print "${GREEN}✓ CMake configuration successful${NC}"
else
    print "${RED}✗ CMake configuration failed${NC}"
    exit 1
fi
print ""

# Step 3: Build the VST3 plugin
print "${YELLOW}Step 3: Building VST3 plugin...${NC}"
# Get number of CPU cores for parallel build
ncpu=$(sysctl -n hw.ncpu)
print "Building with $ncpu parallel jobs..."

cmake --build build --config Release --target JC303_VST3 -j $ncpu

if [[ $? -eq 0 ]]; then
    print "${GREEN}✓ VST3 plugin built successfully${NC}"
else
    print "${RED}✗ Build failed${NC}"
    exit 1
fi
print ""

# Step 4: Check if VST3 was created
VST3_PATH="build/JC303_artefacts/Release/VST3/JC303.vst3"
if [[ ! -d "$VST3_PATH" ]]; then
    print "${RED}Error: VST3 plugin not found at $VST3_PATH${NC}"
    exit 1
fi

# Step 5: Remove old installation if it exists
print "${YELLOW}Step 4: Checking for existing installation...${NC}"
if [[ -d "$VST3_INSTALL_PATH/JC303.vst3" ]]; then
    print "Found existing JC303.vst3, removing..."
    sudo rm -rf "$VST3_INSTALL_PATH/JC303.vst3"
    print "${GREEN}✓ Old installation removed${NC}"
else
    print "No existing installation found"
fi
print ""

# Step 6: Install VST3 to system location
print "${YELLOW}Step 5: Installing VST3 plugin to system location...${NC}"
print "Installing to: $VST3_INSTALL_PATH"
sudo cp -R "$VST3_PATH" "$VST3_INSTALL_PATH/"

if [[ $? -eq 0 ]]; then
    print "${GREEN}✓ VST3 plugin installed successfully${NC}"
else
    print "${RED}✗ Installation failed${NC}"
    exit 1
fi
print ""

# Step 7: Remove quarantine attribute
print "${YELLOW}Step 6: Removing macOS quarantine attribute...${NC}"
sudo xattr -rd com.apple.quarantine "$VST3_INSTALL_PATH/JC303.vst3" 2>/dev/null || true
sudo xattr -cr "$VST3_INSTALL_PATH/JC303.vst3" 2>/dev/null || true  # Also clear other extended attributes
print "${GREEN}✓ Quarantine and extended attributes removed${NC}"
print ""

# Step 8: Set proper permissions
print "${YELLOW}Step 7: Setting proper permissions...${NC}"
sudo chmod -R 755 "$VST3_INSTALL_PATH/JC303.vst3"
print "${GREEN}✓ Permissions set${NC}"
print ""

# Step 9: Verify installation
print "${YELLOW}Step 8: Verifying installation...${NC}"
if [[ -d "$VST3_INSTALL_PATH/JC303.vst3" ]]; then
    print "${GREEN}✓ JC303.vst3 is installed at: $VST3_INSTALL_PATH/JC303.vst3${NC}"
    
    # Check if quarantine attribute is gone
    if xattr "$VST3_INSTALL_PATH/JC303.vst3" 2>/dev/null | grep -q "com.apple.quarantine"; then
        print "${YELLOW}⚠ Warning: Quarantine attribute may still be present${NC}"
    else
        print "${GREEN}✓ No quarantine attribute detected${NC}"
    fi
else
    print "${RED}✗ Installation verification failed${NC}"
    exit 1
fi

print ""
print "${GREEN}=== Installation Complete! ===${NC}"
print "The JC303 VST3 plugin has been successfully built and installed."
print "You may need to restart your DAW or rescan plugins to see JC303."
print ""
print "Plugin location: ${GREEN}$VST3_INSTALL_PATH/JC303.vst3${NC}"

# Optional: Ask if user wants to clean build artifacts
print ""
print "${YELLOW}Do you want to keep the build directory for faster rebuilds? (y/n)${NC}"
read -k 1 -r keep_build
print ""
if [[ ! $keep_build =~ ^[Yy]$ ]]; then
    print "Cleaning build directory..."
    rm -rf build
    print "${GREEN}✓ Build directory removed${NC}"
fi