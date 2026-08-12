import { LightningElement,track } from 'lwc';
import createUploadSession from '@salesforce/apex/folderFileManagerController.createUploadSession';
import uploadChunk from '@salesforce/apex/folderFileManagerController.uploadChunk';


export default class UploadFileToOneDrive extends LightningElement {

       @track file;
    @track isUploadDisabled = true;
    @track uploadMessage;

    CHUNK_SIZE = 2 * 1024 * 1024; // 4 MB

    handleFileChange(event) {
        debugger;
        this.file = event.target.files[0];
        this.isUploadDisabled = !this.file;
        this.uploadMessage = '';
    }

    async startUpload() {
        debugger;
        if (!this.file) {
            return;
        }

        this.uploadMessage = 'Creating upload session...';
        this.isUploadDisabled = true;

        try {
            const uploadUrl = await createUploadSession({ fileName: this.file.name });
            this.uploadMessage = 'Upload session created. Uploading chunks...';
            await this.uploadFileInChunks(uploadUrl);
            this.uploadMessage = 'Upload complete!';
        } catch (error) {
            console.error(error);
            this.uploadMessage = 'Upload failed: ' + (error.body ? error.body.message : error.message);
        } finally {
            this.isUploadDisabled = false;
        }
    }

    async uploadFileInChunks(uploadUrl) {
        debugger;
        const fileSize = this.file.size;
        let start = 0;
        let end = this.CHUNK_SIZE;
        let chunkNumber = 1;

        while (start < fileSize) {
            const chunk = this.file.slice(start, end);
            this.uploadMessage = `Uploading chunk ${chunkNumber} (${start}-${end})...`;

            // Read as Base64
            const base64Chunk = await this.readChunkAsBase64(chunk);

            // Send to Apex
            await uploadChunk({
                uploadUrl: uploadUrl,
                base64Chunk: base64Chunk,
                startByte: start,
                endByte: Math.min(end, fileSize),
                totalSize: fileSize
            });

            start = end;
            end = Math.min(end + this.CHUNK_SIZE, fileSize);
            chunkNumber++;
        }
    }

    readChunkAsBase64(chunk) {
        debugger;
        return new Promise((resolve, reject) => {
            const reader = new FileReader();
            reader.onload = () => {
                // Remove the prefix "data:application/octet-stream;base64,"
                const base64 = reader.result.split(',')[1];
                resolve(base64);
            };
            reader.onerror = reject;
            reader.readAsDataURL(chunk);
        });
    }

}