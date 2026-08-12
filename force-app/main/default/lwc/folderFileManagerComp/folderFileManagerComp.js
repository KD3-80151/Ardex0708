import { LightningElement, api, wire, track } from 'lwc';
import Id from '@salesforce/user/Id';
import Name from '@salesforce/schema/User.Name';
import getDocuments from '@salesforce/apex/folderFileManagerController.getDocuments';
import createFolder from '@salesforce/apex/folderFileManagerController.createFolder';
import createUploadSession from '@salesforce/apex/folderFileManagerController.createUploadSession';
import uploadChunk from '@salesforce/apex/folderFileManagerController.uploadChunk';
import createSubDocumentEmbedUrl from '@salesforce/apex/folderFileManagerController.createSubDocumentEmbedUrl';
import FileUpload from '@salesforce/resourceUrl/FileUpload';
import { getRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class FolderFileManagerComp extends LightningElement {
    img = FileUpload;
    userId = Id;
    userName;
    userProfileName;
    userRoleName;
    selectedFile;
    showButton = false;
    showSpinner = false;
    @track selectedDocumentId = '';
    @track showDocumentDiv = true;
    @track documentList = [];
    @track isShowModal = false;
    @track currectRecordId;
    @track documentName = '';
    @track docId;
    @track isLoading = false;
    fields = [
        Name,
        'User.Profile.Name',
        'User.UserRole.Name'
    ];

    CHUNK_SIZE = 2 * 1024 * 1024; 

    connectedCallback() {
        debugger;
        setTimeout(() => {
            this.fetchDocuments();
              this.refreshComp();
        }, 1000);
    }

    refreshComp() {
        debugger;
        this.fetchDocuments();
        this.selectedDocumentId = '';
        this.documentName = '';
        this.selectedFile = '';
    }
    @api objectApiName;
    @api set recordId(value) {
        this.currectRecordId = value;
    }

    get recordId() {
        return this.currectRecordId;
    }

    @wire(getRecord, { recordId: Id, fields: this.fields })
    userDetails({ error, data }) {
        if (error) {
            this.error = error;
        } else if (data) {
            if (data.fields.Name.value != null) {
                this.userName = data.fields.Name.value;
            }
            if (data.fields.UserRole.value != null) {
                this.userRoleName = data.fields.UserRole.value.fields.Name.value;
            }
            if (data.fields.Profile.value != null) {
                this.userProfileName = data.fields.Profile.value.fields.Name.value;
            }
        }
    }


    fetchDocuments() {
        debugger;
        getDocuments({ accId: this.recordId })
            .then(result => {
                this.documentList = result;
                this.showDocumentDiv = this.documentList.length > 0 ? true : false;
                if(this.docId != ''){
                    const matchedDocument = this.documentList.find(doc => doc.Id === this.docId);
                    if (matchedDocument && matchedDocument.Sub_Documents__r && matchedDocument.Sub_Documents__r.length > 0) {
                        this.selectedContentDocLink = matchedDocument.Sub_Documents__r[0].File_Url__c;
                        this.showDocumentDiv = true;
                        this.showFilePreview = this.selectedContentDocLink != null ? true : false;
                    } else {
                        this.selectedContentDocLink = null;
                    }
                }
            })
            .catch(error => {
                console.error('Error fetching documents:', error);
            });
    }

    handleFileChange(event) {
        debugger;
        this.selectedFile = event.target.files[0];
        this.showButton = true; 
    }

    async handleUpload() {
        debugger;
        console.log('selectedDocId ===> ' + this.selectedDocumentId);
        if (!this.selectedFile) {
            return;
        }
        this.hideModalBox();
        this.uploadMessage = 'Creating upload session...';
        this.isUploadDisabled = true;
        try {
            const uploadUrl = await createUploadSession({ fileName: this.selectedFile.name,folderId: this.selectedDocumentId });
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
        const fileSize = this.selectedFile.size;
        let start = 0;
        let end = this.CHUNK_SIZE;
        let chunkNumber = 1;
        let lastResponseBody;
        while (start < fileSize) {
            const chunk = this.selectedFile.slice(start, end);
            this.uploadMessage = `Uploading chunk ${chunkNumber} (${start}-${end})...`;
            const base64Chunk = await this.readChunkAsBase64(chunk);
            const responseBody = await uploadChunk({uploadUrl: uploadUrl,base64Chunk: base64Chunk,startByte: start,endByte: Math.min(end, fileSize),totalSize: fileSize});
            lastResponseBody = responseBody;
            start = end;
            end = Math.min(end + this.CHUNK_SIZE, fileSize);
            chunkNumber++;
        }
        const finalMetadata = JSON.parse(lastResponseBody);
        const itemId = finalMetadata.id;
        const subDocId = await createSubDocumentEmbedUrl({itemId: itemId,parentDocumentId: this.selectedDocumentId,fileName: this.selectedFile.name});
        this.showToast('Success',this.selectedFile.name + 'File Uploaded Successfully','Success');
        this.refreshComp();
    }

    readChunkAsBase64(chunk) {
        debugger;
        return new Promise((resolve, reject) => {
            const reader = new FileReader();
            reader.onload = () => {
                const base64 = reader.result.split(',')[1];
                resolve(base64);
            };
            reader.onerror = reject;
            reader.readAsDataURL(chunk);
        });
    }
    
    handleDragOver(event) {
        debugger;
        event.preventDefault();
        this.highlightDropArea(event);
    }

    handleDragLeave(event) {
        debugger;
        event.preventDefault();
        this.unhighlightDropArea(event);
    }

    handleDrop(event) {
        debugger;
        event.preventDefault();
        this.unhighlightDropArea(event);
        const files = event.dataTransfer.files;
        if (files.length > 0) {
            this.selectedFile = files[0];
            this.uploadFile(this.selectedFile);
        }
    }

    highlightDropArea(event) {
        debugger;
        const dragDropContainer = this.template.querySelector('.drag-drop-container');
        dragDropContainer.classList.add('highlight');
    }

    unhighlightDropArea(event) {
        debugger;
        const dragDropContainer = this.template.querySelector('.drag-drop-container');
        dragDropContainer.classList.remove('highlight');
    }

    showToast(title, message, variant) {
        const event = new ShowToastEvent({title: title,message: message,variant: variant});
        this.dispatchEvent(event);
    }

    toggleSection(event) {
        const buttonId = event.currentTarget.dataset.buttonid;
        const section = this.template.querySelector(`div[data-id="${buttonId}"] .custom-section-content`);
        const icon = this.template.querySelector(`lightning-icon[data-id="${buttonId}"]`);
        if (section) {
            if (section.classList.contains('is-open')) {
                section.classList.remove('is-open');
                section.style.display = 'none';
                if (icon) {
                    icon.classList.remove('icon-rotated');
                }
            } else {
                section.classList.add('is-open');
                section.style.display = 'block';
                if (icon) {
                    icon.classList.add('icon-rotated');
                }
            }
        }
    }
    
    @track showFilePreview = false;
    @track selectedContentDocLink = '';
    handleContentDocument(event) {
        debugger;
        this.selectedContentDocLink = event.target.dataset.id != null ? event.target.dataset.id : null;
        console.log('selected selectedContentDocLink ===> ' + this.selectedContentDocLink);
        this.showDocumentDiv = true;
        this.showFilePreview = this.selectedContentDocLink != null ? true : false;
      window.open(this.selectedContentDocLink, "_blank");
    }

    showModalBox(event) {
        debugger;
        const documentRecId = event.target.dataset.recid != null ? event.target.dataset.recid : null;
        console.log(' Recid ===> ' + documentRecId);
        this.selectedDocumentId = documentRecId;
        this.isShowModal = true;
        this.locationValue = '';
    }

    hideModalBox() {
        this.isShowModal = false;
    }

    get url() {
        this.selectedContentDocLink;
    }

    @track isShowModalFolder = false;
    showModalBoxFolder() {
        this.isShowModalFolder = true;
    }

    hideModalBoxFolder() {
        this.isShowModalFolder = false;
    }
    handleChangeFolder(event) {
        this.documentName = event.target.value;
    }

    handleFolderCreation() {
        debugger;
        if (this.documentName == null) {
            this.showToast('Error', 'Please enter folder name', 'error');
            return;
        }
        createFolder({ folderName: this.documentName, accId: this.recordId })
            .then(result => {
                if (result == true) {
                    this.showToast('Success', 'Folder uploaded successfully', 'success');
                    this.hideModalBoxFolder();
                } else {
                    this.showToast('Error', 'Error Uploading Folder', 'error');
                }
                this.refreshComp();
            })
            .catch(error => {
                console.log('Error ===> ' + error);
            });
    }
}