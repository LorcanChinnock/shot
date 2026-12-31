for (const button of document.querySelectorAll<HTMLButtonElement>('[data-copy-words]')) {
  const passage = button.closest('.passage')!;
  const status = passage.querySelector<HTMLElement>('[role="status"]')!;
  let reset: ReturnType<typeof setTimeout> | undefined;
  button.addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(button.dataset.copyWords!);
      button.textContent = 'Copied';
      status.textContent = 'Copied to the clipboard';
    } catch {
      getSelection()?.selectAllChildren(passage.querySelector('.text')!);
      button.textContent = 'Press ⌘C';
      status.textContent = 'Selected. Press Command-C to copy.';
    }
    clearTimeout(reset);
    reset = setTimeout(() => {
      button.textContent = 'Copy';
      status.textContent = '';
    }, 2600);
  });
}
