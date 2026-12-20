# Sphinx configuration of sbx's documentation, see https://www.sphinx-doc.org
project   = 'sbx'
copyright = 'Cauldron Development LLC'
extensions = ['myst_parser', 'sphinx_copybutton']
myst_enable_extensions = ['colon_fence', 'deflist']
myst_heading_anchors = 3
exclude_patterns = ['_build']
html_theme = 'furo'
html_title = 'sbx'
copybutton_prompt_text = '$ '
