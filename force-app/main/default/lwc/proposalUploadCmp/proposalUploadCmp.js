import { LightningElement, api, track, wire } from 'lwc';
import { CurrentPageReference } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import FileUpload from '@salesforce/resourceUrl/FileUpload';

//import { getRecord } from 'lightning/uiRecordApi';
//import ACCOUNT_ID from '@salesforce/schema/Opportunity.AccountId';

import getDocumentsOnOpp from '@salesforce/apex/folderFileManagerController.getDocumentsOnOpp';
import createFolder from '@salesforce/apex/folderFileManagerController.createFolder';
import createUploadSession from '@salesforce/apex/folderFileManagerController.createUploadSession';
import uploadChunk from '@salesforce/apex/folderFileManagerController.uploadChunk';
import createSubDocumentWithPublicLink from '@salesforce/apex/folderFileManagerController.createSubDocumentWithPublicLink';
import updateProposalUpload from '@salesforce/apex/specificationOppUpload.updateProposalUpload';

export default class ProposalUploadCmp extends LightningElement {
  img = FileUpload;

  @api recordId;                 
  _pageRefRecordId;

  @track showSpinner = false;
  file = null;
  fileName = '';
  humanFileSize = '';
  uploadedId = null;
  uploadedName = '';
  //@track accountId = null;       

  CHUNK_SIZE = 2 * 1024 * 1024;

  @wire(CurrentPageReference)
  getStateParameters(currentPageReference) {
    debugger;
    if (!currentPageReference) return;
    this._pageRefRecordId =
      currentPageReference?.attributes?.recordId ||
      currentPageReference?.state?.recordId ||
      currentPageReference?.state?.c__recordId ||
      null;
      this.recordId = this._pageRefRecordId;
      console.log('CurrentPageReference Record Id', this._pageRefRecordId);
  }

  get effectiveRecordId() {
    return this.recordId || this._pageRefRecordId || null;
  }

//   @wire(getRecord, { recordId: '$effectiveRecordId', fields: [ACCOUNT_ID] })
//   wiredOpp({ data, error }) {
//     debugger;
//     if (data) {
//       this.accountId = data.fields?.AccountId?.value || null;
//     } else if (error) {
//       this.accountId = null;
//     }
//   }

  handleFileUpload(event) {
    debugger;
    const file = event.target.files?.[0];
    if (!file) {
      this.resetFileState();
      return;
    }
    this.file = file;
    this.fileName = file.name;
    this.humanFileSize = this.prettySize(file.size);
  }

  async handleSubmit() {
    debugger;
    try {
      if (!this.effectiveRecordId) {
        this.showToast('Error', 'No Opportunity Id found.', 'error');
        return;
      }
    //   if (!this.accountId) {
    //     this.showToast('Error', 'No Account linked to this Opportunity.', 'error');
    //     return;
    //   }
      if (!this.file) {
        this.showToast('Error', 'Please select a file first.', 'error');
        return;
      }

      this.showSpinner = true;

      const folderId = await this.ensureProposalFolder(this.recordId);
      console.log('Proposal Document__c Id:', folderId);
      const uploadUrl = await createUploadSession({
        fileName: this.file.name,
        folderId: folderId
      });
        console.log('Upload Session URL:', uploadUrl);

      const finalItemId = await this.uploadFileInChunks(uploadUrl, this.file);

      const subDocId = await createSubDocumentWithPublicLink({
        itemId: finalItemId,
        parentDocumentId: folderId,
        fileName: this.file.name
      });

      this.uploadedId = subDocId;
      this.uploadedName = this.file.name;
      this.showToast('Success', 'File uploaded to Proposal documents.', 'success');
      
      await updateProposalUpload({ oppId: this.effectiveRecordId });
      this.handleCancel();
    } catch (e) {
      this.showToast('Error', this.errMsg(e), 'error');
    } finally {
      this.showSpinner = false;
    }
  }

  async ensureProposalFolder(oppId) {
    debugger;
    let docs = await getDocumentsOnOpp({ oppId });
    console.log('Documents fetched for Account:', docs);
    if (!docs) docs = [];

    let proposal = (docs || []).find(d => (d && d.Name && d.Name.toLowerCase() === 'proposal'));
    if (proposal?.Id) return proposal.Id;

    const created = await createFolder({ folderName: 'Proposal', oppId });
    console.log('Created Proposal folder:', created);
    if (!created) {
      throw new Error('Failed to create Proposal folder');
    }

    let docs2 = await getDocumentsOnOpp({ oppId });
    if (!docs2) docs2 = [];
    proposal = docs2.find(d => (d && d.Name && d.Name.toLowerCase() === 'proposal'));
    if (proposal?.Id) return proposal.Id;

    throw new Error('Proposal folder not found after creation');
  }

  async uploadFileInChunks(uploadUrl, file) {
    debugger;
    const size = file.size;
    let start = 0;
    let end = Math.min(this.CHUNK_SIZE, size);
    let lastResponseBody = null;

    while (start < size) {
      const chunk = file.slice(start, end);
      const base64Chunk = await this.readChunkAsBase64(chunk);

      lastResponseBody = await uploadChunk({
        uploadUrl,
        base64Chunk,
        startByte: start,
        endByte: end,
        totalSize: size
      });

      start = end;
      end = Math.min(end + this.CHUNK_SIZE, size);
    }

    const meta = JSON.parse(lastResponseBody);
    const itemId = meta?.id;
    if (!itemId) throw new Error('Upload completed but itemId not returned.');
    return itemId;
  }

  readChunkAsBase64(blob) {
    return new Promise((resolve, reject) => {
      const reader = new FileReader();
      reader.onload = () => resolve(reader.result.split(',')[1]);
      reader.onerror = reject;
      reader.readAsDataURL(blob);
    });
  }

  handleCancel() {
    this.dispatchEvent(new CloseActionScreenEvent());
    this.closeQuickAction();
  }
  closeQuickAction() {
    debugger;
    this.dispatchEvent(
        new CustomEvent('closeaction', {
            bubbles: true,
            composed: true
        })
    );
    }
  resetFileState() {
    this.file = null;
    this.fileName = '';
    this.humanFileSize = '';
  }

  prettySize(bytes) {
    if (bytes === 0) return '0 B';
    const k = 1024;
    const sizes = ['B', 'KB', 'MB', 'GB'];
    const i = Math.floor(Math.log(bytes) / Math.log(k));
    return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i];
  }

  showToast(title, message, variant) {
    this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
  }

  errMsg(err) {
    return err?.body?.message || err?.message || 'Unexpected error';
  }

  handleDragOver(e) { e.preventDefault(); }
  handleDragLeave(e) { e.preventDefault(); }
  handleDrop(e) { e.preventDefault(); }
}