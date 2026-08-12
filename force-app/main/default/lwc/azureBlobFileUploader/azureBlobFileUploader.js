import { LightningElement, track } from 'lwc';
import getAzureToken from '@salesforce/apex/AzureFileUploaderContoller.getAzureToken';

export default class AzureBlobFileUploader extends LightningElement {
   /* @track fileData;
    @track uploadStatus;
     @track pdfUrl;

    handleFileChange(event) {
        const file = event.target.files[0];
        if (file) {
            this.fileData = {
                fileName: file.name,
                fileContent: file
            };
        }
    }

    uploadToAzure() {
        debugger;
        if (!this.fileData) {
            this.uploadStatus = 'Please select a file first.';
            return;
        }

        const file = this.fileData.fileContent;
        const fileName = this.fileData.fileName ;


        const now = new Date();
        const dateTimeString = now.toISOString().replace(/[:.]/g, '-'); 


        const dotIndex = fileName.lastIndexOf('.');
        const baseName = fileName.substring(0, dotIndex);
        const extension = fileName.substring(dotIndex);


        const newFileName = `${baseName}_${dateTimeString}${extension}`;

        // ✅ Replace this SAS URL and container name with your actual values
        const containerName = 'ardexsfdc';
        const azureSasToken = 'sv=2024-11-04&ss=b&srt=co&sp=rwdlaciytfx&se=2030-08-29T15:34:34Z&st=2025-05-23T07:34:34Z&spr=https&sig=9vYQ9wbULHpd8BXxxAPei26occeVDuFKs2vHBcmIdh0%3D';
        const azureStorageAccount = 'utilazure';
        const blobUrl = `https://${azureStorageAccount}.blob.core.windows.net/${containerName}/${newFileName}?${azureSasToken}`;

        const reader = new FileReader();
        reader.onloadend = () => {
            const arrayBuffer = reader.result;

            fetch(blobUrl, {
                method: 'PUT',
                headers: {
                    'x-ms-blob-type': 'BlockBlob',
                    'Content-Type': file.type || 'application/octet-stream'
                },
                body: arrayBuffer
            })
            .then(response => {
                console.log('response==>'+response);
                if (response.ok) {

                    const baseFileUrl = blobUrl.split('?')[0];
                            const azureSasToken1 = 'sv=2024-11-04&ss=b&srt=co&sp=rwdlaciytfx&se=2030-08-29T15:34:34Z&st=2025-05-23T07:34:34Z&spr=https&sig=9vYQ9wbULHpd8BXxxAPei26occeVDuFKs2vHBcmIdh0%3D';
                   
                    this.uploadStatus = `✅ Upload Successful! File URL: ${blobUrl.split("?")[0]}`;
                    this.pdfUrl = `${baseFileUrl}?${azureSasToken1}`;
                      
                } else {
                    this.uploadStatus = `❌ Upload failed with status ${response.status}`;
                }
            })
            .catch(error => {
                console.error('Upload error:', error);
                this.uploadStatus = `❌ Upload failed: ${error.message}`;
            });
        };

        reader.onerror = () => {
            this.uploadStatus = 'Error reading the file.';
        };

        reader.readAsArrayBuffer(file);
    }

    */



    selectedFile;
    @track uploadStatus = '';

    handleFileChange(event) {
        this.selectedFile = event.target.files[0];
    }

    async uploadToAzure() {
        debugger;
        if (!this.selectedFile) {
            this.uploadStatus = 'Please select a file first.';
            return;
        }

        this.uploadStatus = 'Getting token...';
        try {
            const token = await getAzureToken();

            const fileName = this.selectedFile.name;
            const storageUrl = `https://utilazure.blob.core.windows.net/ardexsfdc/${fileName}`;

            const response = await fetch(storageUrl, {
                method: 'PUT',
                headers: {
                    'Authorization': `Bearer ${token}`,
                    'x-ms-blob-type': 'BlockBlob',
                    'x-ms-version': '2021-06-08',
                    'Content-Type': this.selectedFile.type
                },
                body: this.selectedFile
            });

            if (response.ok) {
                const fileUrl = `https://<STORAGE_ACCOUNT>.blob.core.windows.net/<CONTAINER>/${this.selectedFile.name}`;
    this.uploadStatus = `✅ Upload Successful! File URL: ${fileUrl}`;
            } else {
                const errorText = await response.text();
                this.uploadStatus = `❌ Upload Failed: ${errorText}`;
            }
        } catch (err) {
            this.uploadStatus = `Error: ${err.message}`;
        }
    }
}