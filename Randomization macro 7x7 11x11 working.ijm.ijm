// ImageJ Macro: Randomize Second Channel in Blocks Between Two ROIs
// Specifically processes channel 2 and merges back with original channel 1
// Processes both 7x7 and 11x11 block sizes separately

macro "Randomize_Channel2_Between_ROIs" {
    // Check if an image is open
    if (nImages == 0) {
        showMessage("Error", "Please open a 2-channel image first.");
        exit();
    }
    
    // Get the original image title and ID
    originalTitle = getTitle();
    originalID = getImageID();
    
    // Check if image has exactly 2 channels
    getDimensions(width, height, channels, slices, frames);
    if (channels != 2) {
        showMessage("Error", "This macro requires a 2-channel image. Current image has " + channels + " channels.");
        exit();
    }
    
    // Instructions for ROI setup
    showMessage("ROI Setup Instructions", 
        "You need to draw TWO ROIs:\n\n" +
        "1. First, draw the OUTER ROI (larger area)\n" +
        "2. Press 't' to add it to ROI Manager\n" +
        "3. Then draw the INNER ROI (smaller area inside the first)\n" +
        "4. Press 't' to add it to ROI Manager\n" +
        "5. Click OK when both ROIs are in the ROI Manager\n\n" +
        "Block randomization will occur in the area BETWEEN these two ROIs.");
    
    // Wait for user to set up ROIs
    waitForUser("Draw ROIs", 
        "1. Draw OUTER ROI and press 't'\n" +
        "2. Draw INNER ROI and press 't'\n" +
        "3. Check ROI Manager has 2 ROIs\n" +
        "4. Click OK to continue");
    
    // Check if we have exactly 2 ROIs
    numROIs = roiManager("count");
    if (numROIs != 2) {
        showMessage("Error", "Please add exactly 2 ROIs to the ROI Manager.\n" +
            "Current count: " + numROIs + "\n\n" +
            "Use ROI Manager > Delete to remove ROIs if needed.");
        exit();
    }
    
    print("Found 2 ROIs in ROI Manager");
    
    // Get directory and filename for saving
    dir = getDirectory("image");
    if (dir == "") {
        dir = getDirectory("Choose directory to save output");
    }
    
    // Remove file extension from original title for output naming
    dotIndex = lastIndexOf(originalTitle, ".");
    if (dotIndex > 0) {
        baseName = substring(originalTitle, 0, dotIndex);
    } else {
        baseName = originalTitle;
    }
    
    // Process both 7x7 and 11x11 block sizes
    blockSizes = newArray(7, 11);
    
    for (b = 0; b < blockSizes.length; b++) {
        blockSize = blockSizes[b];
        print("Processing block size: " + blockSize + "x" + blockSize);
        
        // Create a duplicate of the original image to work on (retain original)
        selectImage(originalID);
        run("Duplicate...", "title=Working_Image_" + blockSize + " duplicate");
        workingTitle = "Working_Image_" + blockSize;
        workingID = getImageID();
        
        // Extract channel 1 (unchanged)
        selectImage(workingID);
        run("Duplicate...", "title=Channel1_Copy_" + blockSize + " duplicate channels=1");
        channel1Title = "Channel1_Copy_" + blockSize;
        
        // Extract channel 2 (to be randomized)
        selectImage(workingID);
        run("Duplicate...", "title=Channel2_ToRandomize_" + blockSize + " duplicate channels=2");
        channel2Title = "Channel2_ToRandomize_" + blockSize;
        
        // Work on channel 2 for randomization
        selectWindow(channel2Title);
        
        // Get image properties
        getDimensions(w, h, channels, slices, frames);
        
        // Calculate number of blocks
        numBlocksX = floor(w / blockSize);
        numBlocksY = floor(h / blockSize);
        
        print("Image size: " + w + "x" + h);
        print("Block size: " + blockSize + "x" + blockSize);
        print("Number of complete blocks: " + numBlocksX + "x" + numBlocksY + " = " + (numBlocksX * numBlocksY));
        
        // Collect blocks that are between the two ROIs
        blockData = newArray(0);
        blockPositions = newArray(0);
        validBlocks = 0;
        
        for (by = 0; by < numBlocksY; by++) {
            for (bx = 0; bx < numBlocksX; bx++) {
                startX = bx * blockSize;
                startY = by * blockSize;
                
                // Check if block center is in the area between ROIs
                centerX = startX + blockSize / 2;
                centerY = startY + blockSize / 2;
                
                // Check if center is inside outer ROI (ROI 0)
                roiManager("select", 0);
                inOuterROI = selectionContains(centerX, centerY);
                
                // Check if center is inside inner ROI (ROI 1)
                roiManager("select", 1);
                inInnerROI = selectionContains(centerX, centerY);
                
                // Block is valid if it's in outer ROI but NOT in inner ROI
                includeBlock = inOuterROI && !inInnerROI;
                
                if (includeBlock) {
                    // Store block position
                    blockPositions = Array.concat(blockPositions, startX, startY);
                    
                    // Read block pixels from channel 2
                    blockPixels = newArray(blockSize * blockSize);
                    for (py = 0; py < blockSize; py++) {
                        for (px = 0; px < blockSize; px++) {
                            // Get pixel value from current channel 2 image
                            pixelValue = getPixel(startX + px, startY + py);
                            blockPixels[py * blockSize + px] = pixelValue;
                        }
                    }
                    
                    // Add block to collection
                    blockData = Array.concat(blockData, blockPixels);
                    validBlocks++;
                }
            }
        }
        
        print("Valid blocks between ROIs for randomization (" + blockSize + "x" + blockSize + "): " + validBlocks);
        
        if (validBlocks > 1) {
            // Create array of block indices for shuffling
            blockIndices = newArray(validBlocks);
            for (i = 0; i < validBlocks; i++) {
                blockIndices[i] = i;
            }
            
            // Shuffle block indices using Fisher-Yates algorithm
            for (i = validBlocks - 1; i > 0; i--) {
                j = floor(random() * (i + 1));
                temp = blockIndices[i];
                blockIndices[i] = blockIndices[j];
                blockIndices[j] = temp;
            }
            
            // Write shuffled blocks back to channel 2
            for (i = 0; i < validBlocks; i++) {
                // Get original position
                origPosX = blockPositions[i * 2];
                origPosY = blockPositions[i * 2 + 1];
                
                // Get shuffled block index
                shuffledIndex = blockIndices[i];
                
                // Copy pixels from shuffled block back to channel 2
                for (py = 0; py < blockSize; py++) {
                    for (px = 0; px < blockSize; px++) {
                        pixelIndex = shuffledIndex * blockSize * blockSize + py * blockSize + px;
                        pixelValue = blockData[pixelIndex];
                        // Set pixel value in channel 2
                        setPixel(origPosX + px, origPosY + py, pixelValue);
                    }
                }
            }
            
            print("Blocks successfully randomized in channel 2 (" + blockSize + "x" + blockSize + ")");
            
            // Update display
            updateDisplay();
            
            // Clear any selections before merging
            run("Select None");
            
            // Merge the original channel 1 with the randomized channel 2
            run("Merge Channels...", "c1=[" + channel1Title + "] c2=[" + channel2Title + "] create");
            
            // Rename the merged image
            processedTitle = baseName + "_randomized_ch2_" + blockSize + "x" + blockSize + "_between_ROIs";
            rename(processedTitle);
            
            // Save the processed image
            outputPath = dir + processedTitle + ".tif";
            saveAs("Tiff", outputPath);
            
            print("Macro execution completed for " + blockSize + "x" + blockSize + " at " + getTimeString());
            print("Output file: " + outputPath);
            
            // Clean up intermediate images for this block size
            if (isOpen(channel1Title)) {
                selectWindow(channel1Title);
                close();
            }
            if (isOpen(channel2Title)) {
                selectWindow(channel2Title);
                close();
            }
            if (isOpen(workingTitle)) {
                selectWindow(workingTitle);
                close();
            }
            
        } else {
            print("Not enough blocks for randomization between ROIs (need at least 2 blocks) for " + blockSize + "x" + blockSize);
            if (validBlocks == 0) {
                showMessage("Warning", "No blocks found between the two ROIs for " + blockSize + "x" + blockSize + ".\n" +
                    "Make sure:\n" +
                    "- Outer ROI is larger than inner ROI\n" +
                    "- ROIs are properly positioned\n" +
                    "- There's enough space between them for " + blockSize + "x" + blockSize + " blocks");
            }
            
            // Clean up intermediate images
            if (isOpen(channel1Title)) {
                selectWindow(channel1Title);
                close();
            }
            if (isOpen(channel2Title)) {
                selectWindow(channel2Title);
                close();
            }
            if (isOpen(workingTitle)) {
                selectWindow(workingTitle);
                close();
            }
        }
    }
    
    // Show completion message
    processingInfo = "Processing completed successfully!\n\n" +
        "Original image: " + originalTitle + "\n" +
        "Two randomized images have been created:\n" +
        "1. Randomized with 7x7 blocks\n" +
        "2. Randomized with 11x11 blocks\n" +
        "Check your image directory for the output files.";
    
    showMessage("Macro Complete", processingInfo);
    
    print("Macro execution completed for both 7x7 and 11x11 at " + getTimeString());
    print("Original image and ROIs have been retained");
    
    // Select the original image to make it active
    selectImage(originalID);
}

// Helper function to get current time as string
function getTimeString() {
    getDateAndTime(year, month, dayOfWeek, dayOfMonth, hour, minute, second, msec);
    return "" + year + "-" + (month+1) + "-" + dayOfMonth + " " + hour + ":" + minute + ":" + second;
}